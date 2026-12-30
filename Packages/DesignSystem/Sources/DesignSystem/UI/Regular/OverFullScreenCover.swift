#if os(iOS)
    import SwiftUI
    import UIKit

    struct OverFullScreenCover<Cover: View>: UIViewRepresentable {
        let isPresented: Bool
        let toolbarItemID: String?
        @ViewBuilder let cover: (CGRect?) -> Cover

        func makeUIView(context _: Context) -> UIView {
            let view = UIView()
            view.isUserInteractionEnabled = false
            return view
        }

        func updateUIView(_ view: UIView, context: Context) {
            context.coordinator.update(from: view, isPresented: isPresented, toolbarItemID: toolbarItemID, cover: cover)
        }

        func makeCoordinator() -> Coordinator {
            Coordinator()
        }

        static func dismantleUIView(_: UIView, coordinator: Coordinator) {
            coordinator.close()
        }

        @MainActor
        final class Coordinator {
            private enum Phase {
                case hidden
                case shown(UIHostingController<ClosableCover<Cover>>)
                case closing
            }

            private var phase = Phase.hidden
            private var toolbarFrame: CGRect?
            private var pendingAction: (() -> Void)?

            func update(
                from view: UIView,
                isPresented: Bool,
                toolbarItemID: String?,
                cover: (CGRect?) -> Cover
            ) {
                guard isPresented else {
                    close()
                    return
                }
                switch phase {
                case .closing:
                    return
                case let .shown(host) where host.presentingViewController != nil:
                    host.rootView = closable(cover(toolbarFrame))
                    return
                case .shown, .hidden:
                    break
                }
                guard let window = view.window ?? ActiveWindowScene.current?.keyWindow,
                      var presenter = window.rootViewController
                else {
                    return
                }
                toolbarFrame = toolbarItemID.flatMap {
                    PopoverAnchor.frame(of: $0, in: window) ?? Self.frame(ofBarItem: $0, in: window)
                }
                while let next = presenter.presentedViewController, !next.isBeingDismissed {
                    presenter = next
                }
                let host = UIHostingController(rootView: closable(cover(toolbarFrame)))
                host.modalPresentationStyle = .overFullScreen
                host.view.backgroundColor = .clear
                presenter.present(host, animated: false)
                phase = .shown(host)
            }

            func close() {
                if case let .shown(host) = phase {
                    host.dismiss(animated: false)
                }
                phase = .hidden
            }

            private func close(then action: @escaping () -> Void) {
                guard case let .shown(host) = phase else {
                    action()
                    return
                }
                phase = .closing
                pendingAction = action
                host.dismiss(animated: false) { [weak self] in self?.runPendingAction() }
            }

            private func runPendingAction() {
                let action = pendingAction
                pendingAction = nil
                action?()
            }

            private func closable(_ cover: Cover) -> ClosableCover<Cover> {
                ClosableCover(cover: cover) { [weak self] action in
                    guard let self else { return action() }
                    close(then: action)
                }
            }

            private static func frame(ofBarItem id: String, in window: UIWindow) -> CGRect? {
                navigationBars(in: window)
                    .compactMap(\.topItem)
                    .flatMap(barItems)
                    .first { $0.accessibilityIdentifier == id }?
                    .frame(in: window)
            }

            private static func barItems(of item: UINavigationItem) -> [UIBarButtonItem] {
                let groups = item.leadingItemGroups + item.centerItemGroups + item.trailingItemGroups
                return (item.leftBarButtonItems ?? []) + (item.rightBarButtonItems ?? [])
                    + groups.flatMap(\.barButtonItems)
            }

            private static func navigationBars(in view: UIView) -> [UINavigationBar] {
                if let bar = view as? UINavigationBar {
                    return [bar]
                }
                return view.subviews.flatMap { navigationBars(in: $0) }
            }
        }
    }

    private struct ClosableCover<Cover: View>: View {
        let cover: Cover
        let close: @MainActor (_ then: @escaping () -> Void) -> Void

        var body: some View {
            cover.environment(\.closeDSPopover, DSPopoverCloser(close: close))
        }
    }

    #Preview {
        Color.regularCard.background {
            OverFullScreenCover(isPresented: true, toolbarItemID: nil) { _ in
                PageDim()
            }
        }
    }
#endif
