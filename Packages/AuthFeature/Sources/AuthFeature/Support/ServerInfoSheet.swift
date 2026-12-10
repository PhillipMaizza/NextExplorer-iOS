import DesignSystem
import Localization
import SwiftUI

/// Explains what a "server" is on the first login screen and points newcomers at the setup
/// guide, so someone who opened the app without a NextExplorer instance isn't stuck staring at
/// an address field.
struct ServerInfoSheet: View {
    let onClose: () -> Void
    @Environment(\.openURL) private var openURL
    #if os(iOS)
        @Environment(\.isRegularLayout) private var isRegularLayout
    #endif

    private enum Constants {
        static let maxHeightFraction: CGFloat = 0.9
        static let peek: CGFloat = .space32
        static let macWidth: CGFloat = 600
        static let setupGuide = URL(string: "https://explorer.nxz.ai/quick-launch/overview.html")
        static let shownThreshold = 0.9
    }

    private enum InfoBox: CaseIterable {
        case signIn
        case setUp

        var title: String {
            switch self {
            case .signIn: L10n.Login.serverInfoAdminTitle
            case .setUp: L10n.Login.serverInfoSetupTitle
            }
        }
    }

    @State private var shownBox = InfoBox.signIn
    @State private var scroll = ScrollPosition(idType: InfoBox.self)

    var body: some View {
        #if os(macOS)
            dialogBody
        #else
            if isRegularLayout {
                dialogBody
            } else {
                iosBody
            }
        #endif
    }

    private var dialogBody: some View {
        VStack(alignment: .leading, spacing: FormSheetMetrics.spacing) {
            HStack(alignment: .top, spacing: .space12) {
                DialogHeading(title: L10n.Login.serverInfoTitle, message: paragraphs.first)
                DSCloseButton(style: .dialog, action: onClose)
            }
            HStack(alignment: .top, spacing: .space12) {
                if let setup = paragraphs.dropFirst().first {
                    pathCard(
                        icon: IconKit.serverRack,
                        title: L10n.Login.serverInfoSetupTitle,
                        text: setup,
                        button: (L10n.Login.serverInfoGuide, .primary),
                        action: openGuide
                    )
                }
                pathCard(
                    icon: IconKit.chat,
                    title: L10n.Login.serverInfoAdminTitle,
                    text: L10n.Login.serverInfoAdminBody,
                    button: (L10n.Login.serverInfoBack, .outline),
                    action: onClose
                )
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.space24)
        .frame(width: Constants.macWidth)
        .fittedSheetHeight()
        .regularSheetSurface()
        .presentationSizing(.fitted)
    }

    private var paragraphs: [String] {
        L10n.Login.serverInfoBody.components(separatedBy: "\n\n")
    }

    private func pathCard(
        icon: Image,
        title: String,
        text: String,
        button: (title: String, style: DSButtonStyle),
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
            Button(button.title, action: action)
                .buttonStyle(.regularDS(button.style, size: FormSheetMetrics.buttonSize))
        }
        .padding(.space16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .overlay(
            RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
                .strokeBorder(Color.regularLine)
        )
    }

    private func openGuide() {
        guard let url = Constants.setupGuide else { return }
        openURL(url)
    }

    #if os(iOS)
        private var iosBody: some View {
            DSDynamicHeightSheet(maxHeightFraction: Constants.maxHeightFraction, dragIndicator: .hidden) {
                VStack(alignment: .leading, spacing: .space16) {
                    VStack(alignment: .leading, spacing: .space16) {
                        HStack(alignment: .top) {
                            EmptyGuideTile(icon: IconKit.serverRack, size: .size36)
                            Spacer(minLength: .zero)
                            DSCloseButton(action: onClose)
                        }
                        Text(L10n.Login.serverInfoQuestion)
                            .type(.headline3)
                            .accessibilityAddTraits(.isHeader)
                        Text(L10n.Login.serverInfoIntro)
                            .type(.body2(.regular), style: .secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, .space24)
                    paths
                    pageDots
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, .space24)
            }
        }

        private var paths: some View {
            ScrollView(.horizontal) {
                HStack(spacing: .space12) {
                    box(icon: IconKit.key, title: L10n.Login.serverInfoAdminTitle) {
                        need(IconKit.globe, L10n.Login.serverInfoNeedAddress, L10n.Login.serverInfoNeedAddressDetail)
                        need(IconKit.person, L10n.Login.serverInfoNeedAccount, L10n.Login.serverInfoNeedAccountDetail)
                        need(
                            IconKit.shield,
                            L10n.Login.serverInfoNeedCertificate,
                            L10n.Login.serverInfoNeedCertificateDetail
                        )
                        Spacer(minLength: .zero)
                        DSButton(L10n.Login.serverInfoBack, style: .primary, action: onClose)
                    }
                    .id(InfoBox.signIn)
                    box(icon: IconKit.serverRack, title: L10n.Login.serverInfoSetupTitle) {
                        if let setup = paragraphs.dropFirst().first {
                            Text(setup)
                                .type(.body2(.regular), style: .secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: .zero)
                        DSButton(L10n.Login.serverInfoGuide, style: .outline, action: openGuide)
                    }
                    .id(InfoBox.setUp)
                }
                .scrollTargetLayout()
                .fixedSize(horizontal: false, vertical: true)
            }
            .contentMargins(.horizontal, .space24, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollIndicators(.hidden)
            .scrollPosition($scroll)
            .onScrollTargetVisibilityChange(idType: InfoBox.self, threshold: Constants.shownThreshold) { visible in
                shownBox = visible.first ?? shownBox
            }
        }

        private var pageDots: some View {
            HStack(spacing: .zero) {
                ForEach(InfoBox.allCases, id: \.self) { box in
                    Button {
                        withAnimation(DSMotion.pageTransition) { scroll.scrollTo(id: box) }
                    } label: {
                        Circle()
                            .fill(box == shownBox ? Color.accent : Color.tertiaryText)
                            .frame(width: .space8, height: .space8)
                            .padding(.horizontal, .space4)
                            .padding(.vertical, .space16)
                            .contentShape(Rectangle())
                            .padding(.vertical, -.space16)
                    }
                    .buttonStyle(DSPressableButtonStyle())
                    .accessibilityLabel(box.title)
                    .accessibilityAddTraits(box == shownBox ? .isSelected : [])
                }
            }
            .frame(maxWidth: .infinity)
            .animation(DSMotion.quickFade, value: shownBox)
        }

        private func box(icon: Image, title: String, @ViewBuilder content: () -> some View) -> some View {
            VStack(alignment: .leading, spacing: .space12) {
                EmptyGuideTile(icon: icon, size: .size36)
                Text(title)
                    .type(.body1(.semibold))
                    .accessibilityAddTraits(.isHeader)
                content()
            }
            .padding(.space16)
            .frame(maxHeight: .infinity, alignment: .top)
            .containerRelativeFrame(.horizontal, alignment: .leading) { width, _ in width - Constants.peek }
            .background(
                RoundedRectangle(cornerRadius: .radiusLarge, style: .continuous)
                    .fill(Color.regularRow)
            )
            .overlay(
                RoundedRectangle(cornerRadius: .radiusLarge, style: .continuous)
                    .strokeBorder(Color.regularLine, lineWidth: .borderWidthHairline)
            )
        }

        private func need(_ icon: Image, _ title: String, _ detail: String) -> some View {
            HStack(spacing: .space12) {
                icon
                    .iconFrame(.iconSmall)
                    .foregroundStyle(Color.accentText)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: .space2) {
                    Text(title).type(.body2(.regular))
                    Text(detail).type(.body3(.regular), style: .secondary)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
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
