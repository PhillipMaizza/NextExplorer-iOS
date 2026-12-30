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
}

/// The Branding pane: the server's name and icon, edited in place and saved from the header.
/// The address is fixed for the session.
public struct RegularServerSettingsPane: View {
    @Bindable var store: StoreOf<ServerDetailsFeature>

    public init(store: StoreOf<ServerDetailsFeature>) {
        self.store = store
    }

    @State private var isChoosingIcon = false

    public var body: some View {
        FormPage {
            #if os(iOS)
                detailsCard
            #else
                iconAndNameRows
            #endif
        }
        .disabled(store.isSaving)
        .fileImporter(isPresented: $isChoosingIcon, allowedContentTypes: [.image]) { result in
            guard case let .success(url) = result else { return }
            store.send(.logoFileChosen(url))
        }
        .onAppear { store.send(.onAppear) }
    }

    #if os(iOS)
        private var detailsCard: some View {
            VStack(alignment: .leading, spacing: .space12) {
                ServerDetailsFields(
                    serverURL: store.serverURL,
                    name: $store.nameDraft.sending(\.nameChanged),
                    nameError: store.nameError,
                    onSubmit: { store.send(.updateButtonTapped) }
                )
            }
            .padding(.space24)
            .regularGroupedRows()
            .serverLogoOnEdge {
                ServerLogoPicker(
                    branding: store.branding,
                    serverURL: store.serverURL,
                    pendingLogoData: store.pendingLogoData,
                    onCamera: { store.send(.cameraButtonTapped) },
                    onGallery: { store.send(.galleryButtonTapped) },
                    onFile: { isChoosingIcon = true }
                )
            }
            .frame(maxWidth: .dialogWidthMedium)
            .padding(.top, ServerLogoPicker.edgeOverlap)
            .frame(maxWidth: .infinity)
            .serverLogoPickers(store)
        }
    #else
        @ViewBuilder
        private var iconAndNameRows: some View {
            FormGroup {
                FormRow {
                    HStack(spacing: .space16) {
                        ServerLogoThumbnail(
                            branding: store.branding,
                            serverURL: store.serverURL,
                            size: Metrics.logoSize,
                            overrideImageData: store.pendingLogoData
                        )
                        VStack(alignment: .leading, spacing: .space4) {
                            Text(store.nameDraft.isEmpty ? L10n.ServerDetails.namePlaceholder : store.nameDraft)
                                .type(.headline4)
                            Text(store.serverURL.absoluteString)
                                .type(.body3(.regular), style: .secondary)
                                .textSelection(.enabled)
                        }
                        .lineLimit(1)
                        .truncationMode(.middle)
                    }
                } control: {
                    Button(L10n.ServerDetails.changeLogo) { isChoosingIcon = true }
                        .buttonStyle(.ds(.secondary, size: .small))
                }
                .frame(minHeight: Metrics.iconRowHeight)
            }
            VStack(alignment: .leading, spacing: .space8) {
                DialogField(L10n.ServerDetails.nameLabel) {
                    DSTextField(
                        L10n.ServerDetails.nameLabel,
                        text: $store.nameDraft.sending(\.nameChanged),
                        prompt: Text(L10n.ServerDetails.namePlaceholder),
                        error: store.nameError
                    )
                    .onSubmit { store.send(.updateButtonTapped) }
                }
                .frame(maxWidth: .dialogWidthMedium, alignment: .leading)
                FormFootnote(L10n.ServerDetails.urlFootnote)
            }
        }
    #endif
}

#Preview("Branding") {
    RegularServerSettingsPane(
        store: Store(initialState: ServerDetailsFeature.State(
            serverURL: SampleServer.cloudURL,
            branding: Branding(appName: SampleName.rivendellCloud, appLogoUrl: Branding.defaultLogoPath)
        )) { ServerDetailsFeature() } withDependencies: { $0.filesClient = .previewValue }
    )
    .previewCanvas(.settingsWindow)
}
