import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SampleData
import SwiftUI
import UniformTypeIdentifiers

private enum Metrics {
    static let logoSize: CGFloat = .size56
    static let iconRowHeight: CGFloat = 92
    static let nameFieldWidth: CGFloat = 280
}

/// The Server pane: the server's name and icon, edited in place and saved from the header.
/// The address is fixed for the session.
public struct RegularServerSettingsPane: View {
    @Bindable var store: StoreOf<ServerDetailsFeature>
    let availability: ServerAvailability

    public init(store: StoreOf<ServerDetailsFeature>, availability: ServerAvailability) {
        self.store = store
        self.availability = availability
    }

    @State private var isChoosingIcon = false

    public var body: some View {
        FormPage {
            FormGroup {
                FormRow {
                    HStack(spacing: .space16) {
                        ServerLogoThumbnail(
                            branding: store.branding,
                            serverURL: store.serverURL,
                            size: Metrics.logoSize,
                            overrideImageData: store.pendingLogoData
                        )
                        Text(L10n.MacSettings.icon)
                    }
                } control: {
                    Button(L10n.ServerDetails.changeLogo) { isChoosingIcon = true }
                        .buttonStyle(.regularDS(.secondary, size: .small))
                }
                .frame(minHeight: Metrics.iconRowHeight)
                FormRow(L10n.ServerDetails.nameLabel) {
                    DSTextField(
                        L10n.ServerDetails.nameLabel,
                        text: $store.nameDraft.sending(\.nameChanged),
                        prompt: L10n.ServerDetails.namePlaceholder
                    )
                    .frame(width: Metrics.nameFieldWidth)
                    .onSubmit { store.send(.updateButtonTapped) }
                }
                if let nameError = store.nameError {
                    DSNote(nameError, kind: .error)
                }
            }
            VStack(alignment: .leading, spacing: .space8) {
                FormGroup {
                    FormRow(L10n.ServerDetails.urlLabel) {
                        Text(store.serverURL.absoluteString)
                            .type(.body2(.regular), style: .secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                    }
                }
                FormFootnote(L10n.ServerDetails.urlFootnote)
            }
            RegularServerAvailabilityGroups(availability: availability, showsAddress: false)
            if let error = store.errorMessage {
                DSNote(error, kind: .error)
            }
        }
        .disabled(store.isSaving)
        .fileImporter(isPresented: $isChoosingIcon, allowedContentTypes: [.image]) { result in
            guard case let .success(url) = result else { return }
            store.send(.logoFileChosen(url))
        }
        .onAppear { store.send(.onAppear) }
    }
}

#Preview("Server") {
    RegularServerSettingsPane(
        store: Store(initialState: ServerDetailsFeature.State(
            serverURL: SampleServer.cloudURL,
            branding: Branding(appName: SampleName.rivendellCloud, appLogoUrl: Branding.defaultLogoPath)
        )) { ServerDetailsFeature() } withDependencies: { $0.filesClient = .previewValue },
        availability: ServerAvailability(address: "nas.local", version: "3.1.0", missing: [.trash, .fileVersions])
    )
    .previewCanvas(.settingsWindow)
}
