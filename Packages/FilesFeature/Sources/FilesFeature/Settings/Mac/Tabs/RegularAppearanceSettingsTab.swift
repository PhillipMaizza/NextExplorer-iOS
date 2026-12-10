import AppStorageKeys
import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Metrics {
    static let visibleLanguageRows = 6
    static let flagWidth: CGFloat = .size20
}

struct RegularAppearanceSettingsTab<Notice: View>: View {
    @ViewBuilder let notice: () -> Notice

    @AppStorage(AppStorageKeys.appearanceMode) private var appearance = AppearanceMode.system
    @AppStorage(AppStorageKeys.appLanguage) private var appLanguage = ""

    var body: some View {
        FormPage {
            notice()
            VStack(alignment: .leading, spacing: .space8) {
                FormGroupTitle(L10n.Settings.groupTheme)
                RegularAppearanceTiles(selection: $appearance)
            }
            FormGroup(L10n.Settings.rowLanguage) {
                languageList
            }
        }
    }

    private func selectLanguage(_ code: String) {
        LocalizationOverride.apply(code.isEmpty ? nil : code)
        appLanguage = code
    }

    private var languageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                FormRows {
                    languageRow(L10n.Language.systemDefault, code: "") {
                        IconKit.web.iconFrame(ActionMenuMetrics.iconSize)
                            .foregroundStyle(Color.regularChromeSecondary)
                    }
                    ForEach(LocalizationOverride.supportedLanguages, id: \.self) { code in
                        languageRow(LocalizationOverride.displayName(for: code), code: code) {
                            Text(LocalizationOverride.flag(for: code) ?? "")
                        }
                    }
                }
            }
            .regularHeight(points: ControlHeight.formRow.points(ofRows: Metrics.visibleLanguageRows))
            .onAppear { proxy.scrollTo(appLanguage, anchor: .center) }
        }
        .accessibilityIdentifier(AccessibilityIdentifiers.Settings.languagePicker)
    }

    private func languageRow(
        _ title: String,
        code: String,
        @ViewBuilder leading: () -> some View
    ) -> some View {
        let isSelected = appLanguage == code
        let leadingView = leading()
        return Button { selectLanguage(code) } label: {
            FormRow {
                HStack(spacing: .space12) {
                    leadingView
                        .frame(width: Metrics.flagWidth)
                        .accessibilityHidden(true)
                    Text(title)
                }
            } control: {
                if isSelected {
                    IconKit.checkmark
                        .bold()
                        .foregroundStyle(Color.accent)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .id(code)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

extension RegularAppearanceSettingsTab where Notice == EmptyView {
    init() {
        self.init { EmptyView() }
    }
}

#Preview("Appearance") {
    RegularAppearanceSettingsTab()
        .previewCanvas(.settingsPane)
}

#Preview("Appearance, locked") {
    RegularAppearanceSettingsTab {
        DSNote(L10n.LockedSettings.note(User.preview.username), kind: .warning)
    }
    .previewCanvas(.settingsPane)
}
