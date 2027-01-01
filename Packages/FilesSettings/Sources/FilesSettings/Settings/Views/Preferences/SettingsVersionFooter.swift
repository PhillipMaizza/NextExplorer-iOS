import AppStorageKeys
import ComposableArchitecture
import DesignSystem
import Localization
import SwiftUI
import TipJarFeature

private enum Constants {
    static let footerTopPadding: CGFloat = .space8
    static let versionLogoSize: CGFloat = .size24
    static let versionLogoSpacing: CGFloat = .zero
}

/// The bottom of the Settings root: the logo and version, the credits and the tip
/// prompt.
struct SettingsVersionFooter: View {
    let store: StoreOf<SettingsFeature>
    @AppStorage(AppStorageKeys.isSupporter) private var isSupporter = false

    /// "Like the app? Support the project" as one wrapping line. Only the second half is bold and
    /// accented so it reads as the tappable part; the lead in stays regular weight.
    private var tipPrompt: Text {
        Text(L10n.Settings.creditsLikeApp + " ").fontWeight(.regular)
            + Text(L10n.TipJar.title).fontWeight(.bold).foregroundColor(.accentText)
    }

    var body: some View {
        VStack(spacing: .space16) {
            VStack(spacing: Constants.versionLogoSpacing) {
                IconKit.logo
                    .resizable()
                    .scaledToFit()
                    .frame(width: Constants.versionLogoSize, height: Constants.versionLogoSize)
                    .accessibilityHidden(true)
                Text(AppDiagnostics.versionText)
                    .type(.body3(.semibold), style: .tertiary)
                if isSupporter {
                    SupporterMark().padding(.top, .space8)
                }
            }
            VStack(spacing: .space4) {
                // `.body3(.regular)` is the same 14pt/subheadline metrics as label4 but
                // regular weight (label4 is semibold, and `.type` bakes that weight in
                // too close to the Text for an outer `.fontWeight` to override).
                Text(L10n.Settings.creditsMadeBy)
                    .type(.body3(.regular), style: .tertiary)
                Button {
                    store.send(.tipJarButtonTapped)
                } label: {
                    tipPrompt.type(.body3(.semibold), style: .tertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, Constants.footerTopPadding)
    }
}

#Preview {
    SettingsVersionFooter(store: Store(initialState: .preview) { SettingsFeature() })
        .padding()
}
