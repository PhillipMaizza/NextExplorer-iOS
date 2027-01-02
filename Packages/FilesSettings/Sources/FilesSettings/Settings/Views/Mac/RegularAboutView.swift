#if os(macOS)
    import AppKit
#endif
import AppStorageKeys
import CoreModels
import DesignSystem
import Localization
import SwiftUI
import TipJarFeature

private enum Metrics {
    static let iconSize: CGFloat = 88
    static let contentWidth: CGFloat = .dialogWidthLarge
    static let windowWidth: CGFloat = 600
    static let settingsTopInset: CGFloat = .space48
}

#if os(macOS)
    /// The Mac's About NextExplorer window (app menu). It works signed out too, unlike the
    /// Settings window and its Info pane.
    public struct RegularAboutView: View {
        public static let windowID = "about"

        private let onTip: (@MainActor () -> Void)?
        @State private var isShowingLicenses = false

        public init(onTip: (@MainActor () -> Void)? = nil) {
            self.onTip = onTip
        }

        public var body: some View {
            RegularAboutContent(onTip: onTip) { isShowingLicenses = true }
                .padding(.space32)
                .frame(width: Metrics.windowWidth)
                .macLicensesSheet(isPresented: $isShowingLicenses)
        }
    }
#endif

struct RegularSettingsInfoPane: View {
    let onTip: @MainActor () -> Void
    let onLicenses: () -> Void

    var body: some View {
        ScrollView {
            RegularAboutContent(onTip: onTip, onLicenses: onLicenses)
                .padding(.top, Metrics.settingsTopInset)
                .padding(.bottom, .space32)
                .padding(.horizontal, .space40)
                .frame(maxWidth: .infinity)
        }
    }
}

struct RegularAboutContent: View {
    var onTip: (@MainActor () -> Void)?
    let onLicenses: () -> Void

    @Environment(\.openURL) private var openURL
    @AppStorage(AppStorageKeys.isSupporter) private var isSupporter = false

    var body: some View {
        VStack(spacing: .space24) {
            identity
            VStack(spacing: .space16) {
                FormGroup {
                    if let onTip {
                        FormRow {
                            RegularFormIconLabel(L10n.Settings.creditsLikeApp, icon: IconKit.heart)
                        } control: {
                            Button(L10n.TipJar.title, action: onTip)
                                .buttonStyle(.ds(.primary, size: .small))
                        }
                    }
                    RegularFormLinkRow(L10n.Settings.rowRateApp, icon: IconKit.star, destination: .external) {
                        openURL(AppIdentity.reviewPage)
                    }
                    RegularFormLinkRow(
                        L10n.MacSettings.support,
                        icon: IconKit.help,
                        destination: .external
                    ) {
                        openURL(AppLinks.supportMail)
                    }
                }
                FormGroup {
                    RegularFormLinkRow(
                        L10n.Settings.rowPrivacyPolicy,
                        icon: IconKit.handRaised,
                        destination: .external
                    ) {
                        openURL(AppLinks.privacy)
                    }
                    RegularFormLinkRow(L10n.Settings.rowTermsOfUse, icon: IconKit.document, destination: .external) {
                        openURL(AppLinks.terms)
                    }
                    RegularFormLinkRow(L10n.Settings.rowOpenSourceLicenses, icon: IconKit.kindCode, action: onLicenses)
                }
                Text(L10n.Settings.creditsMadeBy)
                    .type(.body3(.regular), style: .secondary)
            }
            .frame(maxWidth: Metrics.contentWidth)
        }
    }

    private var identity: some View {
        VStack(spacing: .space12) {
            appIcon
                .accessibilityHidden(true)
            VStack(spacing: .space4) {
                Text(AppIdentity.name).type(.display)
                Text(AppDiagnostics.versionText)
                    .type(.body2(.regular), style: .secondary)
                    .textSelection(.enabled)
                if isSupporter {
                    SupporterMark().padding(.top, .space4)
                }
            }
        }
    }

    private var appIcon: some View {
        #if os(macOS)
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .frame(width: Metrics.iconSize, height: Metrics.iconSize)
        #else
            DSLogoMark(size: Metrics.iconSize)
        #endif
    }
}

#if os(macOS)
    #Preview("About") {
        RegularAboutView(onTip: {})
    }

    #Preview("About, dark") {
        RegularAboutView(onTip: {})
            .environment(\.colorScheme, .dark)
    }

    #Preview("About, no tip jar") {
        RegularAboutView()
    }
#endif

#Preview("Settings Info") {
    RegularSettingsInfoPane(onTip: {}, onLicenses: {})
        .previewCanvas(.settingsWindow)
        .background(Color.regularCard)
}
