#if os(macOS)
    import AppStorageKeys
    import ComposableArchitecture
    import DesignSystem
    import Localization
    import SwiftUI

    struct MacFilesSettingsTab: View {
        let showHiddenFiles: Binding<Bool>?
        let isOfficeEditorAvailable: Bool

        @AppStorage(AppStorageKeys.renderHTMLPages) private var shouldRenderHTMLPages = false
        @AppStorage(AppStorageKeys.renderMarkdownPages) private var shouldRenderMarkdownPages = false
        @AppStorage(AppStorageKeys.showFilenameExtensions) private var shouldShowFilenameExtensions = true
        @AppStorage(AppStorageKeys.openOfficeInEditor) private var shouldOpenOfficeInEditor = true

        var body: some View {
            MacFormPage {
                MacFormGroup(L10n.Settings.groupFileLists) {
                    MacSwitchRow(L10n.Settings.toggleShowExtensions, isOn: $shouldShowFilenameExtensions)
                    if let showHiddenFiles {
                        MacSwitchRow(L10n.Settings.toggleShowHiddenFiles, isOn: showHiddenFiles)
                    }
                }
                MacFormGroup(L10n.Settings.groupPreviews) {
                    MacSwitchRow(L10n.Settings.toggleRenderMarkdown, isOn: $shouldRenderMarkdownPages)
                    MacSwitchRow(L10n.Settings.toggleRenderHTML, isOn: $shouldRenderHTMLPages)
                }
                if isOfficeEditorAvailable {
                    VStack(alignment: .leading, spacing: .space8) {
                        MacFormGroup(L10n.Settings.sectionOnlyOffice) {
                            MacSwitchRow(L10n.Settings.toggleOpenInOnlyOffice, isOn: $shouldOpenOfficeInEditor)
                        }
                        MacFormFootnote(L10n.Settings.toggleOpenInOnlyOfficeFooter)
                    }
                }
            }
        }
    }

    extension MacFilesSettingsTab {
        init(store: StoreOf<SettingsFeature>) {
            self.init(
                showHiddenFiles: Bindable(store).preferences.shouldShowHiddenFiles.sending(\.setShowHiddenFiles),
                isOfficeEditorAvailable: store.isOfficeEditorAvailable
            )
        }
    }

    #Preview("Files") {
        MacFilesSettingsTab(store: Store(initialState: .macPreview) { SettingsFeature() })
            .previewCanvas(.settingsPane)
    }

    #Preview("Files, ONLYOFFICE on the server") {
        MacFilesSettingsTab(showHiddenFiles: .constant(false), isOfficeEditorAvailable: true)
            .previewCanvas(.settingsPane)
    }

    #Preview("Files, signed out") {
        MacFilesSettingsTab(showHiddenFiles: nil, isOfficeEditorAvailable: false)
            .previewCanvas(.settingsPane)
    }
#endif
