#if os(iOS)
    import SwiftUI
    import UIKit

    struct OverFullScreenCover<Cover: View>: UIViewRepresentable {
        let isPresented: Bool
        @ViewBuilder let cover: () -> Cover

        func makeUIView(context _: Context) -> UIView {
            let view = UIView()
            view.isUserInteractionEnabled = false
            return view
        }

        func updateUIView(_ view: UIView, context: Context) {
            context.coordinator.update(from: view, isPresented: isPresented, cover: cover)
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
            private var pendingAction: (() -> Void)?

            func update(from view: UIView, isPresented: Bool, cover: () -> Cover) {
                guard isPresented else {
                    close()
                    return
                }
                switch phase {
                case .closing:
                    return
                case let .shown(host) where host.presentingViewController != nil:
                    host.rootView = closable(cover())
                    return
                case .shown, .hidden:
                    break
                }
                guard let window = view.window ?? ActiveWindowScene.current?.keyWindow,
                      var presenter = window.rootViewController
                else {
                    return
                }
                while let next = presenter.presentedViewController, !next.isBeingDismissed {
                    presenter = next
                }
                let host = UIHostingController(rootView: closable(cover()))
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
            OverFullScreenCover(isPresented: true) {
                PageDim()
            }
        }
    }
#endif
