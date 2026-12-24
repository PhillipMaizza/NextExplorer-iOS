import CoreModels
import SwiftUI

public extension View {
    func liftsToasts() -> some View {
        modifier(ToastLift())
    }

    func raisesToast(_ message: Binding<DSToastMessage?>) -> some View {
        modifier(ToastRequest(message: message))
    }
}

private struct ToastLift: ViewModifier {
    @State private var id = UUID()
    @State private var height = CGFloat.zero
    @State private var isShown = false

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGFloat.self, of: \.size.height) {
                height = $0
                if isShown { DSToastPresenter.shared.setAccessory(id, height: $0) }
            }
            .onAppear {
                isShown = true
                DSToastPresenter.shared.setAccessory(id, height: height)
            }
            .onDisappear {
                isShown = false
                DSToastPresenter.shared.setAccessory(id, height: nil)
            }
    }
}

private struct ToastRequest: ViewModifier {
    @Binding var message: DSToastMessage?
    @State private var owner = DSToastOwner()
    @Environment(\.isRegularLayout) private var isRegularLayout

    func body(content: Content) -> some View {
        if isRegularLayout {
            content.dsToast($message)
        } else {
            content.onChange(of: message, initial: true) { _, newValue in
                DSToastPresenter.shared.set(newValue, owner: owner.id, dismiss: { message = nil })
            }
        }
    }
}

#Preview("Raised by a control") {
    @Previewable @State var message: DSToastMessage? = .success(SampleName.savedToDocuments)
    Color.backgroundPrimary
        .overlay { Color.clear.frame(width: .size44, height: .size44).raisesToast($message) }
        .dsToast(shown: nil)
}
