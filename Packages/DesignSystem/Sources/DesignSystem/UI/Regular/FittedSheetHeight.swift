import SwiftUI

extension View {
    func fittedSheetHeight() -> some View {
        modifier(FittedSheetHeight())
    }
}

private struct FittedSheetHeight: ViewModifier {
    #if os(iOS)
        @State private var size = CGSize.zero
    #endif

    func body(content: Content) -> some View {
        #if os(iOS)
            content
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
                .background(PreferredContentSize(size: size))
                .frame(maxHeight: .infinity, alignment: .top)
        #else
            content
        #endif
    }
}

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
                guard let sheet = view?.presentedRoot, sheet.preferredContentSize != size else { return }
                sheet.preferredContentSize = size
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
    .background(Color.macCard)
}
