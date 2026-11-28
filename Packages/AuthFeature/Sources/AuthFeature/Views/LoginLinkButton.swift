#if os(iOS)
    import DesignSystem
    import SwiftUI

    struct LoginLinkButton: View {
        let title: String
        let action: () -> Void

        var body: some View {
            Button(action: action) {
                Text(title)
                    .type(.body2(.semibold), style: .custom(.accentText))
                    .frame(minHeight: .size44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(DSPressableButtonStyle())
        }
    }

    #Preview {
        LoginLinkButton(title: "What is a server?", action: {})
            .padding(.space24)
    }
#endif
