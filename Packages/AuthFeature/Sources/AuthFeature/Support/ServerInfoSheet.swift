import DesignSystem
import Localization
import SwiftUI

/// Explains what a "server" is on the first login screen and points newcomers at the setup
/// guide, so someone who opened the app without a NextExplorer instance isn't stuck staring at
/// an address field. Presented from the `(i)` button beside the "Where's your instance" title.
struct ServerInfoSheet: View {
    let onClose: () -> Void
    @Environment(\.openURL) private var openURL

    private enum Constants {
        static let maxHeightFraction: CGFloat = 0.8
        static let macWidth: CGFloat = 440
        static let setupGuide = URL(string: "https://explorer.nxz.ai/quick-launch/overview.html")
    }

    var body: some View {
        #if os(macOS)
            VStack(alignment: .leading, spacing: FormSheetMetrics.spacing) {
                DialogHeading(title: L10n.Login.serverInfoTitle, message: paragraphs.first)
                if let guide = paragraphs.dropFirst().first {
                    guideCard(guide)
                }
                DialogButtons(
                    confirmTitle: nil,
                    cancelTitle: L10n.Common.close,
                    onCancel: onClose,
                    onConfirm: {}
                )
            }
            .padding(.space24)
            .frame(width: Constants.macWidth)
            .fittedSheetHeight()
            .macSheetSurface()
            .presentationSizing(.fitted)
        #else
            iosBody
        #endif
    }

    private var paragraphs: [String] {
        L10n.Login.serverInfoBody.components(separatedBy: "\n\n")
    }

    #if os(macOS)
        private func guideCard(_ text: String) -> some View {
            VStack(alignment: .leading, spacing: .space12) {
                IconKit.server
                    .iconFrame(.iconMedium)
                    .foregroundStyle(Color.accentText)
                    .accessibilityHidden(true)
                Text(text)
                    .type(.body2(.regular), style: .secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button(L10n.Login.serverInfoGuide, action: openGuide)
                    .buttonStyle(.macDS(.primary, size: FormSheetMetrics.buttonSize))
            }
            .padding(.space16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(
                RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
                    .strokeBorder(Color.macLine)
            )
        }
    #endif

    private func openGuide() {
        guard let url = Constants.setupGuide else { return }
        openURL(url)
    }

    #if os(iOS)
        private var iosBody: some View {
            DSDynamicHeightSheet(maxHeightFraction: Constants.maxHeightFraction) {
                VStack(alignment: .leading, spacing: .space24) {
                    DSSheetHeader(
                        icon: IconKit.info,
                        title: L10n.Login.serverInfoTitle,
                        tint: .primaryDS,
                        closeAccessibilityLabel: L10n.Common.close,
                        onClose: onClose
                    )
                    Text(L10n.Login.serverInfoBody)
                        .type(.body1(.regular), style: .secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, .space24)
                .padding(.vertical, .space24)
            } footer: {
                DSSheetFooter {
                    HStack(spacing: .space12) {
                        guideButton
                        closeButton
                    }
                }
            }
        }
    #endif

    #if os(iOS)
        private var closeButton: some View {
            DSButton(L10n.Common.close, style: .outline, action: onClose)
        }

        private var guideButton: some View {
            DSButton(L10n.Login.serverInfoGuide, style: .primary, action: openGuide)
        }
    #endif
}

#Preview {
    Color.backgroundPrimary
        .ignoresSafeArea()
        .sheet(isPresented: .constant(true)) {
            ServerInfoSheet(onClose: {})
        }
}
