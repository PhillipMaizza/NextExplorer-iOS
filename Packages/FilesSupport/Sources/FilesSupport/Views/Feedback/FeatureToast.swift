import DesignSystem
import SwiftUI

private struct FeatureToastModifier: ViewModifier {
    let error: String?
    let success: String?
    let extraBottomInset: CGFloat
    let placement: DSToastPlacement

    @State private var message: DSToastMessage?

    func body(content: Content) -> some View {
        content
            .dsToast($message, extraBottomInset: extraBottomInset, placement: placement)
            .onChange(of: error) { _, newValue in
                if let newValue {
                    let parts = ErrorMessageParts(newValue)
                    message = .notice(parts.title, reason: parts.advice, style: .failure)
                }
            }
            .onChange(of: success) { _, newValue in
                if let newValue {
                    message = .success(newValue)
                }
            }
    }
}

public extension View {
    func featureToast(
        error: String?,
        success: String? = nil,
        extraBottomInset: CGFloat = 0,
        placement: DSToastPlacement = .screen
    ) -> some View {
        modifier(FeatureToastModifier(
            error: error,
            success: success,
            extraBottomInset: extraBottomInset,
            placement: placement
        ))
    }
}
