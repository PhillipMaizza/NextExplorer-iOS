import SwiftUI

public extension View {
    func fittedSheetHeight() -> some View {
        modifier(FittedSheetHeight())
    }
}

private struct FittedSheetHeight: ViewModifier {
    @State private var size = CGSize.zero

    func body(content: Content) -> some View {
        let measured = content
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
        #if os(iOS)
            ScrollView {
                measured
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .ignoresSafeArea(.container, edges: .bottom)
            .background(PreferredContentSize(size: size))
        #else
            measured
                .background(SheetWindowSize(size: size))
        #endif
    }
}

#if os(macOS)
    private struct SheetWindowSize: NSViewRepresentable {
        private static let resizeThreshold: CGFloat = 0.5

        let size: CGSize

        func makeNSView(context _: Context) -> NSView {
            NSView()
        }

        func updateNSView(_ view: NSView, context _: Context) {
            guard size != .zero else { return }
            let size = size
            DispatchQueue.main.async { [weak view] in
                guard let window = view?.window, window.sheetParent != nil else { return }
                let content = window.contentRect(forFrameRect: window.frame)
                let height = min(size.height, window.screen?.visibleFrame.height ?? size.height)
                guard abs(content.height - height) > Self.resizeThreshold else { return }
                var frame = window.frameRect(forContentRect: NSRect(
                    origin: content.origin,
                    size: CGSize(width: size.width, height: height)
                ))
                frame.origin.y = window.frame.maxY - frame.height
                window.setFrame(frame, display: true, animate: false)
            }
        }
    }
#endif

#if os(iOS)
    private struct PreferredContentSize: UIViewRepresentable {
        let size: CGSize

        func makeUIView(context _: Context) -> UIView {
            let view = UIView()
            view.isUserInteractionEnabled = false
            return view
        }

        func updateUIView(_ view: UIView, context _: Context) {
            guard size != .zero else { return }
            let size = size
            DispatchQueue.main.async { [weak view] in
                guard let sheet = view?.presentedRoot else { return }
                let isOverSheet = sheet.presentingViewController?.presentingViewController != nil
                let addedInset = isOverSheet ? .zero : sheet.view.window?.safeAreaInsets.bottom ?? .zero
                let fitted = CGSize(width: size.width, height: size.height - addedInset)
                guard sheet.preferredContentSize != fitted else { return }
                sheet.preferredContentSize = fitted
            }
        }
    }

    private extension UIView {
        var presentedRoot: UIViewController? {
            var responder: UIResponder? = next
            while let current = responder, !(current is UIViewController) {
                responder = current.next
            }
            guard var controller = responder as? UIViewController else { return nil }
            while let parent = controller.parent {
                controller = parent
            }
            return controller.presentingViewController == nil ? nil : controller
        }
    }
#endif

#Preview("Fitted sheet content") {
    VStack(alignment: .leading, spacing: .space16) {
        Text(verbatim: "Create Share Link").type(.headline4)
        Text(verbatim: "Anyone with link").type(.body2(.regular))
    }
    .padding(.space24)
    .fittedSheetHeight()
    .frame(width: FormSheetMetrics.width)
    .background(Color.regularCard)
}
