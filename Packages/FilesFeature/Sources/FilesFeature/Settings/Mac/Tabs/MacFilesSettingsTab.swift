#if os(macOS)
    import AppStorageKeys
    import ComposableArchitecture
    import DesignSystem
    import Localization
    import SwiftUI

    struct MacFilesSettingsTab: View {
        let showHiddenFiles: Binding<Bool>?

        @AppStorage(AppStorageKeys.renderHTMLPages) private var shouldRenderHTMLPages = false
        @AppStorage(AppStorageKeys.renderMarkdownPages) private var shouldRenderMarkdownPages = false
        @AppStorage(AppStorageKeys.showFilenameExtensions) private var shouldShowFilenameExtensions = true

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
            }
        }
    }

    extension MacFilesSettingsTab {
        init(store: StoreOf<SettingsFeature>) {
            self.init(showHiddenFiles: Bindable(store).preferences.shouldShowHiddenFiles.sending(\.setShowHiddenFiles))
        }
    }

    #Preview("Files") {
        MacFilesSettingsTab(store: Store(initialState: .macPreview) { SettingsFeature() })
            .previewCanvas(.settingsPane)
    }

    #Preview("Files, signed out") {
        MacFilesSettingsTab(showHiddenFiles: nil)
            .previewCanvas(.settingsPane)
    }
#endif
