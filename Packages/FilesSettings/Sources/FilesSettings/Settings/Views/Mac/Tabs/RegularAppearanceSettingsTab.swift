import AppStorageKeys
import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Metrics {
    static let visibleLanguageRows: CGFloat = 10.75
    static let languageColumns = Array(repeating: GridItem(.flexible(), spacing: .zero), count: 3)
    static let flagWidth: CGFloat = .size20
}

struct RegularAppearanceSettingsTab<Notice: View>: View {
    @ViewBuilder let notice: () -> Notice

    @AppStorage(AppStorageKeys.appearanceMode) private var appearance = AppearanceMode.system
    @AppStorage(AppStorageKeys.appLanguage) private var appLanguage = ""
    @Environment(\.screen) private var screen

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

    @ViewBuilder
    private var languageList: some View {
        if screen == .padPortrait {
            ScrollViewReader { proxy in
                ScrollView {
                    FormRows { languageRows }
                }
                .regularHeight(points: ControlHeight.formRow.points * Metrics.visibleLanguageRows)
                .onAppear { proxy.scrollTo(appLanguage, anchor: .center) }
            }
            .accessibilityIdentifier(AccessibilityIdentifiers.Settings.languagePicker)
        } else {
            LazyVGrid(columns: Metrics.languageColumns, spacing: .zero) { languageRows }
                .accessibilityIdentifier(AccessibilityIdentifiers.Settings.languagePicker)
        }
    }

    @ViewBuilder
    private var languageRows: some View {
        languageRow(L10n.Language.systemDefault, code: "") {
            IconKit.web.iconFrame(ActionMenuMetrics.iconSize)
                .foregroundStyle(Color.secondaryDS)
        }
        ForEach(LocalizationOverride.supportedLanguages, id: \.self) { code in
            languageRow(LocalizationOverride.displayName(for: code), code: code) {
                Text(LocalizationOverride.flag(for: code) ?? "")
            }
        }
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
