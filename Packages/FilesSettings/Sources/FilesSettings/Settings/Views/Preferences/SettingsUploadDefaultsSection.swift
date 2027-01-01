import ComposableArchitecture
import DesignSystem
import FilesServerSettings
import FilesSupport
import Localization
import SwiftUI

/// "Shared Files": the folder files shared from other apps start in, and Upload Without Asking.
struct SettingsUploadDefaultsSection: View {
    @Bindable var store: StoreOf<UploadDefaultsFeature>
    let filter: SettingsSearchFilter

    var body: some View {
        if filter.anyMatch([
            L10n.Settings.uploadDefaultsRow,
            L10n.Settings.uploadDefaultsFolder,
            L10n.Settings.uploadDefaultsWithoutAsking,
        ]) {
            Section {
                DSNavigationRow(
                    title: L10n.Settings.uploadDefaultsFolder,
                    icon: IconKit.folder,
                    accessory: .navigation(value: store.folderTitle)
                ) {
                    store.send(.chooseFolderButtonTapped)
                }
                DSToggleRow(
                    title: L10n.Settings.uploadDefaultsWithoutAsking,
                    subtitle: store.hasFolder ? nil : L10n.Settings.uploadDefaultsNeedsFolder,
                    icon: IconKit.upload,
                    isOn: $store.defaults.shouldUploadWithoutAsking.sending(\.shouldUploadWithoutAskingChanged)
                )
                .disabled(!store.hasFolder)
                .dsDimmed(!store.hasFolder)
                if store.hasFolder {
                    Button(L10n.Settings.uploadDefaultsClear) { store.send(.askEachTimeButtonTapped) }
                        .type(.body2(.regular), style: .secondary)
                }
            } header: {
                SettingsSectionHeader(L10n.Settings.uploadDefaultsRow)
            } footer: {
                Text(L10n.Settings.uploadDefaultsFooter)
                    .type(.body3(.regular), style: .secondary)
                    .listFooterEdge()
            }
            .listRowBackground(Color.backgroundSecondary)
        }
        if filter.anyMatch([L10n.Uploads.navigationTitle, L10n.Settings.maxUploadSize]) {
            Section {
                SettingsNumberRow(
                    title: L10n.Settings.maxUploadSize,
                    footer: L10n.Settings.maxUploadSizeHelp,
                    icon: IconKit.resize,
                    unit: .megabytes,
                    range: UploadDefaultsFeature.State.maxUploadMegabytesRange,
                    step: UploadDefaultsFeature.State.maxUploadMegabytesStep,
                    value: store.maxUploadMegabytes
                ) { store.send(.maxUploadMegabytesChanged($0)) }
            } header: {
                SettingsSectionHeader(L10n.Uploads.navigationTitle)
            }
            .listRowBackground(Color.backgroundSecondary)
        }
    }
}

#Preview("Ask each time") {
    List {
        SettingsUploadDefaultsSection(store: .uploadDefaultsPreview(), filter: SettingsSearchFilter(query: ""))
    }
}

#Preview("Default folder, without asking") {
    List {
        SettingsUploadDefaultsSection(
            store: .uploadDefaultsPreview(folder: "Photos/Phone", withoutAsking: true),
            filter: SettingsSearchFilter(query: "")
        )
    }
}

extension StoreOf<UploadDefaultsFeature> {
    static func uploadDefaultsPreview(
        folder: String? = nil,
        withoutAsking: Bool = false
    ) -> StoreOf<UploadDefaultsFeature> {
        var state = UploadDefaultsFeature.State(
            serverURL: ServerSettingsPreview.serverURL,
            accountID: "preview"
        )
        state.defaults = .init(folderPath: folder, shouldUploadWithoutAsking: withoutAsking)
        return Store(initialState: state) { EmptyReducer() }
    }
}
