#if os(iOS)
    import SwiftUI
    import UIKit

    struct SwipeBackEnabler: UIViewControllerRepresentable {
        var canGoBack: () -> Bool = { true }
        var onBlocked: () -> Void = {}

        func makeUIViewController(context _: Context) -> Host {
            Host()
        }

        func updateUIViewController(_ host: Host, context _: Context) {
            host.canGoBack = canGoBack
            host.onBlocked = onBlocked
        }

        final class Host: UIViewController, UIGestureRecognizerDelegate {
            var canGoBack: () -> Bool = { true }
            var onBlocked: () -> Void = {}
            private var previousDelegates: [ObjectIdentifier: UIGestureRecognizerDelegate] = [:]

            private var owner: UINavigationController? {
                if let navigationController {
                    return navigationController
                }
                return sequence(first: view as UIResponder?, next: { $0?.next })
                    .compactMap { $0 as? UIViewController }
                    .compactMap(\.navigationController)
                    .first
            }

            private var recognizers: [UIGestureRecognizer] {
                guard let owner else { return [] }
                var found = [owner.interactivePopGestureRecognizer].compactMap(\.self)
                if #available(iOS 26.0, *), let content = owner.interactiveContentPopGestureRecognizer {
                    found.append(content)
                }
                return found
            }

            override func didMove(toParent parent: UIViewController?) {
                super.didMove(toParent: parent)
                install()
            }

            override func viewDidAppear(_ animated: Bool) {
                super.viewDidAppear(animated)
                install()
            }

            override func viewWillDisappear(_ animated: Bool) {
                super.viewWillDisappear(animated)
                for recognizer in recognizers where recognizer.delegate === self {
                    recognizer.delegate = previousDelegates[ObjectIdentifier(recognizer)]
                }
                previousDelegates.removeAll()
            }

            private func install() {
                for recognizer in recognizers {
                    if recognizer.delegate !== self {
                        previousDelegates[ObjectIdentifier(recognizer)] = recognizer.delegate
                        recognizer.delegate = self
                    }
                    recognizer.isEnabled = true
                }
            }

            func gestureRecognizerShouldBegin(_: UIGestureRecognizer) -> Bool {
                guard (owner?.viewControllers.count ?? 0) > 1 else { return false }
                guard canGoBack() else {
                    onBlocked()
                    return false
                }
                return true
            }
        }
    }
#endif
