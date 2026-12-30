import ComposableArchitecture
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

struct RegularUploadDefaultsSection: View {
    @Bindable var store: StoreOf<UploadDefaultsFeature>

    var body: some View {
        VStack(alignment: .leading, spacing: .space24) {
            VStack(alignment: .leading, spacing: .space8) {
                FormGroup(L10n.Settings.uploadDefaultsRow) {
                    FormRow(L10n.Settings.uploadDefaultsFolder) {
                        PopupMenu(L10n.Settings.uploadDefaultsFolder, valueLabel: store.folderTitle) {
                            Button(L10n.ShareUpload.folderChoose) { store.send(.chooseFolderButtonTapped) }
                            if store.hasFolder {
                                Button(L10n.Settings.uploadDefaultsClear) { store.send(.askEachTimeButtonTapped) }
                            }
                        }
                    }
                    RegularSwitchRow(
                        L10n.Settings.uploadDefaultsWithoutAsking,
                        isOn: $store.defaults.shouldUploadWithoutAsking.sending(\.shouldUploadWithoutAskingChanged)
                    )
                    .disabled(!store.hasFolder)
                }
                FormFootnote(L10n.Settings.uploadDefaultsFooter)
            }
            FormGroup(L10n.Uploads.navigationTitle) {
                RegularStepperRow(
                    L10n.Settings.maxUploadSize,
                    help: L10n.Settings.maxUploadSizeHelp,
                    value: store.maxUploadMegabytes,
                    range: UploadDefaultsFeature.State.maxUploadMegabytesRange,
                    step: UploadDefaultsFeature.State.maxUploadMegabytesStep,
                    unit: .megabytes
                ) { store.send(.maxUploadMegabytesChanged($0)) }
            }
        }
        .onAppear { store.send(.onAppear) }
    }
}

#Preview("Shared files") {
    FormPage {
        RegularUploadDefaultsSection(store: .uploadDefaultsPreview(folder: "Photos/Mac", withoutAsking: true))
    }
    .previewCanvas(.settingsPane)
}
