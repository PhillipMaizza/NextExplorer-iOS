import DesignSystem
import SwiftUI

private enum Metrics {
    #if os(macOS)
        static let minHeight: CGFloat = .zero
    #else
        static let minHeight: CGFloat = .size44
    #endif
}

struct LoginLinkButton: View {
    let title: String
    var icon: Image?
    var style: Typography.TextStyle = .custom(.accent)
    var iconColor = Color.accentText
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: .space8) {
                icon?.iconFrame(.iconXSmall).foregroundStyle(iconColor)
                Text(title)
            }
            .type(.body2(.semibold), style: style)
            .frame(minHeight: Metrics.minHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(DSPressableButtonStyle())
    }
}

#Preview {
    LoginLinkButton(title: "What is a server?", action: {})
        .padding(.space24)
}
