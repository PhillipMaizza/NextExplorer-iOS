import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI
#if os(macOS)
    import NXTAppKit
#endif
#if os(iOS)
    import UIKit
#endif

private enum Metrics {
    static let contentSpacing: CGFloat = .space16
    static let horizontalPadding: CGFloat = .space16
}

/// Admin only editor for the server's app name and logo, pushed from the Settings Branding row.
/// Mirrors the web client's `SettingsBranding.vue`. The server address is fixed and read only.
public struct ServerDetailsView: View {
    @Bindable var store: StoreOf<ServerDetailsFeature>

    public init(store: StoreOf<ServerDetailsFeature>) {
        self.store = store
    }

    public var body: some View {
        ScrollView {
            detailsCard
                .disabled(store.isSaving)
                .padding(.horizontal, Metrics.horizontalPadding)
                .padding(.top, ServerLogoPicker.edgeOverlap + Metrics.contentSpacing)
                .padding(.bottom, Metrics.contentSpacing)
        }
        .backgroundGradient(bottomEdge: .faded)
        .settingsSaveBar(SettingsSaveBar(
            saveTitle: L10n.ServerDetails.updateButton,
            isSaving: store.isSaving,
            isSaveEnabled: store.isSaveEnabled,
            isDirty: store.isDirty,
            failure: store.errorMessage.map(SettingsFailure.save),
            onSave: { store.send(.updateButtonTapped) },
            onDiscard: { store.send(.discardButtonTapped) }
        ))
        .navigationTitle(L10n.Settings.rowBranding)
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .serverLogoPickers(store)
        .onAppear { store.send(.onAppear) }
    }

    private var detailsCard: some View {
        Card {
            ServerDetailsFields(
                serverURL: store.serverURL,
                name: $store.nameDraft.sending(\.nameChanged),
                nameError: store.nameError,
                onSubmit: { store.send(.updateButtonTapped) }
            )
        }
        .serverLogoOnEdge {
            ServerLogoPicker(
                branding: store.branding,
                serverURL: store.serverURL,
                pendingLogoData: store.pendingLogoData,
                onCamera: { store.send(.cameraButtonTapped) },
                onGallery: { store.send(.galleryButtonTapped) }
            )
        }
    }
}

// MARK: - Previews

@MainActor
private func previewStore(
    branding: Branding = Branding(appName: SampleName.rivendellCloud, appLogoUrl: Branding.defaultLogoPath),
    _ mutate: @Sendable (inout ServerDetailsFeature.State) -> Void = { _ in }
) -> StoreOf<ServerDetailsFeature> {
    var state = ServerDetailsFeature.State(
        serverURL: URL(string: "https://cloud.rivendell.example.com")!,
        branding: branding
    )
    mutate(&state)
    return Store(initialState: state) {
        ServerDetailsFeature()
    } withDependencies: {
        $0.filesClient = .previewValue
        $0.filesClient.fetchBranding = { _ in branding }
    }
}

/// A sample logo for the previews: an indigo square with a white dot in the middle.
private enum PreviewLogo {
    static let side: CGFloat = 200
    static let dotInset: CGFloat = side / 4
    static var bounds: CGRect {
        CGRect(x: 0, y: 0, width: side, height: side)
    }

    static var dot: CGRect {
        bounds.insetBy(dx: dotInset, dy: dotInset)
    }
}

private let previewLogoData: Data = {
    #if os(macOS)
        let image = PlatformImageRenderer.image(size: PreviewLogo.bounds.size, opaque: true) { context in
            context.setFillColor(NSColor.systemIndigo.cgColor)
            context.fill(PreviewLogo.bounds)
            context.setFillColor(NSColor.white.cgColor)
            context.fillEllipse(in: PreviewLogo.dot)
        }
        return image?.jpegData(compressionQuality: ServerDetailsFeature.logoJPEGQuality) ?? Data()
    #else
        let renderer = UIGraphicsImageRenderer(size: PreviewLogo.bounds.size)
        return renderer.image { ctx in
            UIColor.systemIndigo.setFill()
            ctx.fill(PreviewLogo.bounds)
            UIColor.white.setFill()
            ctx.cgContext.fillEllipse(in: PreviewLogo.dot)
        }.jpegData(compressionQuality: ServerDetailsFeature.logoJPEGQuality) ?? Data()
    #endif
}()

#Preview("Default logo") {
    NavigationStack { ServerDetailsView(store: previewStore()) }
}

#Preview("Photo picked: dirty") {
    NavigationStack {
        ServerDetailsView(store: previewStore {
            $0.nameDraft = SampleName.rivendellCloud
            $0.pendingLogoData = previewLogoData
        })
    }
}

#Preview("Saving") {
    NavigationStack {
        ServerDetailsView(store: previewStore {
            $0.nameDraft = "Imladris"
            $0.isSaving = true
        })
    }
}

#Preview("Save error") {
    NavigationStack {
        ServerDetailsView(store: previewStore {
            $0.nameDraft = "Imladris"
            $0.errorMessage = "Couldn't reach the server. Check your connection and try again."
        })
    }
}

#Preview("Empty name") {
    NavigationStack {
        ServerDetailsView(store: previewStore { $0.nameDraft = "" })
    }
}
