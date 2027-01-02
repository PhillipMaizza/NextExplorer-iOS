#if os(iOS)
    import DesignSystem
    import Localization
    import SwiftUI

    struct GalleryKeys: View {
        @Binding var page: Int
        let onClose: () -> Void
        @Environment(\.layoutDirection) private var layoutDirection

        var body: some View {
            Group {
                Button("") { page += layoutDirection == .rightToLeft ? 1 : -1 }
                    .keyboardShortcut(.leftArrow, modifiers: [])
                Button("") { page += layoutDirection == .rightToLeft ? -1 : 1 }
                    .keyboardShortcut(.rightArrow, modifiers: [])
                Button("", action: onClose)
                    .keyboardShortcut(.cancelAction)
            }
            .opacity(0)
            .accessibilityHidden(true)
        }
    }

    #Preview {
        GalleryKeys(page: .constant(0), onClose: {})
    }
#endif
