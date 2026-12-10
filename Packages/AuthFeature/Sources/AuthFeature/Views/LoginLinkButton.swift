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
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .type(.body2(.semibold), style: .custom(.accentText))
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
