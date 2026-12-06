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
        static let macWidth: CGFloat = 600
        static let setupGuide = URL(string: "https://explorer.nxz.ai/quick-launch/overview.html")
    }

    var body: some View {
        #if os(macOS)
            VStack(alignment: .leading, spacing: FormSheetMetrics.spacing) {
                HStack(alignment: .top, spacing: .space12) {
                    DialogHeading(title: L10n.Login.serverInfoTitle, message: paragraphs.first)
                    DialogCloseButton(action: onClose)
                }
                HStack(alignment: .top, spacing: .space12) {
                    if let setup = paragraphs.dropFirst().first {
                        pathCard(
                            icon: IconKit.serverRack,
                            title: L10n.Login.serverInfoSetupTitle,
                            text: setup,
                            buttonTitle: L10n.Login.serverInfoGuide,
                            style: .primary,
                            action: openGuide
                        )
                    }
                    pathCard(
                        icon: IconKit.chat,
                        title: L10n.Login.serverInfoAdminTitle,
                        text: L10n.Login.serverInfoAdminBody,
                        buttonTitle: L10n.Login.serverInfoBack,
                        style: .outline,
                        action: onClose
                    )
                }
                .fixedSize(horizontal: false, vertical: true)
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
        private func pathCard(
            icon: Image,
            title: String,
            text: String,
            buttonTitle: String,
            style: DSButtonStyle,
            action: @escaping () -> Void
        ) -> some View {
            VStack(alignment: .leading, spacing: .space12) {
                icon
                    .iconFrame(.iconMedium)
                    .foregroundStyle(Color.accent)
                    .accessibilityHidden(true)
                Text(title).type(.body1(.semibold))
                Text(text)
                    .type(.body2(.regular), style: .secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: .zero)
                Button(buttonTitle, action: action)
                    .buttonStyle(.macDS(style, size: FormSheetMetrics.buttonSize))
            }
            .padding(.space16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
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
