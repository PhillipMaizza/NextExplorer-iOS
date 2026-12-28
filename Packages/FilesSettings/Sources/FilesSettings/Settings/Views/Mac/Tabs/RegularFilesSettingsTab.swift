import AppStorageKeys
import ComposableArchitecture
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

struct RegularFilesSettingsTab: View {
    let showHiddenFiles: Binding<Bool>?
    let isOfficeEditorAvailable: Bool

    @AppStorage(AppStorageKeys.renderHTMLPages) private var shouldRenderHTMLPages = false
    @AppStorage(AppStorageKeys.renderMarkdownPages) private var shouldRenderMarkdownPages = false
    @AppStorage(AppStorageKeys.showFilenameExtensions) private var shouldShowFilenameExtensions = true
    @AppStorage(AppStorageKeys.showExtensionWhenRenaming) private var shouldShowExtensionWhenRenaming = false
    @AppStorage(AppStorageKeys.openOfficeInEditor) private var shouldOpenOfficeInEditor = true

    var body: some View {
        FormPage {
            FormGroup(L10n.Settings.groupFileLists) {
                RegularSwitchRow(L10n.Settings.toggleShowExtensions, isOn: $shouldShowFilenameExtensions)
                RegularSwitchRow(
                    L10n.Settings.toggleShowExtensionWhenRenaming,
                    help: L10n.Settings.toggleShowExtensionWhenRenamingInfo,
                    isOn: $shouldShowExtensionWhenRenaming
                )
                if let showHiddenFiles {
                    RegularSwitchRow(L10n.Settings.toggleShowHiddenFiles, isOn: showHiddenFiles)
                }
            }
            #if os(iOS)
                RegularDateFormatGroup()
            #endif
            FormGroup(L10n.Settings.groupPreviews) {
                RegularSwitchRow(L10n.Settings.toggleRenderMarkdown, isOn: $shouldRenderMarkdownPages)
                RegularSwitchRow(L10n.Settings.toggleRenderHTML, isOn: $shouldRenderHTMLPages)
            }
            if isOfficeEditorAvailable {
                VStack(alignment: .leading, spacing: .space8) {
                    FormGroup(L10n.Settings.sectionOnlyOffice) {
                        RegularSwitchRow(L10n.Settings.toggleOpenInOnlyOffice, isOn: $shouldOpenOfficeInEditor)
                    }
                    FormFootnote(L10n.Settings.toggleOpenInOnlyOfficeFooter)
                }
            }
        }
    }
}

#if os(iOS)
    private struct RegularDateFormatGroup: View {
        @AppStorage(AppStorageKeys.dateDisplayFormat) private var format = DateDisplayFormat.system
        @AppStorage(AppStorageKeys.includeTimeInDates) private var shouldIncludeTime = false

        var body: some View {
            FormGroup(L10n.Settings.rowDateFormat) {
                FormRow(L10n.Settings.rowDateFormat) {
                    DSPopup(L10n.Settings.rowDateFormat, valueLabel: format.title, selection: $format) {
                        ForEach(DateDisplayFormat.allCases) { Text($0.title).tag($0) }
                    }
                }
                RegularSwitchRow(L10n.Settings.dateFormatShowTime, isOn: $shouldIncludeTime)
            }
        }
    }
#endif

extension RegularFilesSettingsTab {
    init(store: StoreOf<SettingsFeature>) {
        self.init(
            showHiddenFiles: Bindable(store).preferences.shouldShowHiddenFiles
                .sending(\.preferences.showHiddenFilesToggled),
            isOfficeEditorAvailable: store.serverInfo.isOfficeEditorAvailable
        )
    }
}

#Preview("Files") {
    RegularFilesSettingsTab(store: Store(initialState: .preview) { SettingsFeature() })
        .previewCanvas(.settingsPane)
}

#Preview("Files, ONLYOFFICE on the server") {
    RegularFilesSettingsTab(showHiddenFiles: .constant(false), isOfficeEditorAvailable: true)
        .previewCanvas(.settingsPane)
}

#Preview("Files, signed out") {
    RegularFilesSettingsTab(showHiddenFiles: nil, isOfficeEditorAvailable: false)
        .previewCanvas(.settingsPane)
}
