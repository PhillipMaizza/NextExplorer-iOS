import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Foundation
import Localization
import NXTFoundation
import PhotosUI
import SwiftUI

/// An admin editing the server's branding, app name and logo, via `PATCH /api/settings`
/// (and `POST /api/settings/upload-logo` for a new image). Mirrors the web client's
/// `SettingsBranding.vue`. Reached from the server row in Settings; non admins never get here.
///
/// The server URL itself is fixed (it's the authenticated session's) and shown read only.
@Reducer
public struct ServerDetailsFeature {
    /// The largest an app name the server will store (`sanitizeBranding` truncates at 100).
    static let maxNameLength = 100
    /// The server rejects a logo over 2 MB; the client enforces the same before uploading.
    static let maxLogoBytes = 2 * ByteSize.mebibyte
    static let maxLogoSourceBytes = 64 * ByteSize.mebibyte

    public enum Picker: Equatable, Sendable {
        case camera
        case cameraDenied
        case gallery
    }

    @ObservableState
    public struct State: Equatable {
        let serverURL: URL
        /// Branding as last known from the server: the baseline the form edits against.
        var branding: Branding
        var nameDraft: String
        /// A picked but unsaved logo, already downscaled and JPEG encoded by the view.
        var pendingLogoData: Data?
        public var isSaving = false
        var errorMessage: String?
        var picker: Picker?
        var galleryItem: PhotosPickerItem?
        @Shared(.inMemory(Branding.sharedKey)) var sharedBranding = Branding()

        init(serverURL: URL, branding: Branding) {
            self.serverURL = serverURL
            self.branding = branding
            nameDraft = branding.appName
        }

        var trimmedName: String {
            nameDraft.trimmed
        }

        var isNameValid: Bool {
            !trimmedName.isEmpty && trimmedName.count <= ServerDetailsFeature.maxNameLength
        }

        /// Shown under the field once it's been cleared: the draft starts as the current
        /// name, so an empty value is always a deliberate edit, not "not filled in yet".
        var nameError: String? {
            trimmedName.isEmpty ? L10n.ServerDetails.nameErrorEmpty : nil
        }

        public var isDirty: Bool {
            pendingLogoData != nil || trimmedName != branding.appName
        }

        public var isSaveEnabled: Bool {
            isDirty && isNameValid && !isSaving
        }
    }

    public enum Action: BindableAction, Equatable, Sendable {
        case binding(BindingAction<State>)
        case cameraButtonTapped
        case cameraAccessResolved(isGranted: Bool)
        case galleryButtonTapped
        case pickerClosed
        case pickerDismissed(Picker)
        case onAppear
        case brandingResponse(Result<Branding, FilesClientError>)
        case nameChanged(String)
        case logoFileChosen(URL)
        case logoBytesChosen(Data)
        case logoImageChosen(PickedLogoImage)
        case logoPicked(Data)
        case logoPickFailed
        case updateButtonTapped
        case discardButtonTapped
        case saveResponse(Result<Branding, FilesClientError>)
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.cameraAccess) var cameraAccess
    @Dependency(\.pickedFile) var pickedFile
    @Dependency(\.galleryPhoto) var galleryPhoto

    private static func logoResult(_ image: PlatformImage?) -> Action {
        image.flatMap(prepareLogo).map(Action.logoPicked) ?? .logoPickFailed
    }

    private enum CancelID { case load, save }

    init() {}

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .cameraButtonTapped:
                return .run { [cameraAccess] send in
                    await send(.cameraAccessResolved(isGranted: cameraAccess.resolve()))
                }

            case let .cameraAccessResolved(isGranted):
                state.picker = isGranted ? .camera : .cameraDenied
                return .none

            case .galleryButtonTapped:
                state.picker = .gallery
                return .none

            case .pickerClosed:
                state.picker = nil
                return .none

            case let .pickerDismissed(picker):
                if state.picker == picker {
                    state.picker = nil
                }
                return .none

            case .onAppear:
                guard !state.isSaving else { return .none }
                let serverURL = state.serverURL
                let filesClient = filesClient
                return .run { send in
                    try await send(.brandingResponse(apiResult { try await filesClient.fetchBranding(serverURL) }))
                }
                .cancellable(id: CancelID.load, cancelInFlight: true)

            case let .brandingResponse(.success(branding)):
                let nameWasUntouched = state.nameDraft == state.branding.appName
                state.branding = branding
                state.$sharedBranding.withLock { $0 = branding }
                if nameWasUntouched {
                    state.nameDraft = branding.appName
                }
                return .none

            case .brandingResponse(.failure):
                // Best effort: the caller already passed in the shared branding, so a failed
                // refresh just means the form edits against a possibly stale baseline.
                return .none

            case let .nameChanged(value):
                state.nameDraft = String(value.prefix(ServerDetailsFeature.maxNameLength))
                state.errorMessage = nil
                return .none

            case let .logoFileChosen(url):
                let pickedFile = pickedFile
                return .run(priority: .userInitiated) { send in
                    let data = try? await pickedFile.read(url, ServerDetailsFeature.maxLogoSourceBytes)
                    await send(Self.logoResult(data.flatMap(PlatformImage.init(data:))))
                }

            case .binding(\.galleryItem):
                guard let item = state.galleryItem else { return .none }
                state.galleryItem = nil
                let galleryPhoto = galleryPhoto
                return .run { send in
                    guard let picked = await galleryPhoto.load(item) else {
                        await send(.logoPickFailed)
                        return
                    }
                    guard !Task.isCancelled else { return }
                    await send(.logoBytesChosen(picked))
                }

            case .binding:
                return .none

            case let .logoBytesChosen(bytes):
                guard bytes.count <= ServerDetailsFeature.maxLogoSourceBytes else { return .send(.logoPickFailed) }
                return .run(priority: .userInitiated) { send in
                    await send(Self.logoResult(PlatformImage(data: bytes)))
                }

            case let .logoImageChosen(picked):
                return .run(priority: .userInitiated) { send in await send(Self.logoResult(picked.image)) }

            case let .logoPicked(data):
                state.pendingLogoData = data
                state.errorMessage = nil
                return .none

            case .logoPickFailed:
                state.errorMessage = L10n.ServerDetails.logoErrorTooLarge
                return .none

            case .discardButtonTapped:
                state.nameDraft = state.branding.appName
                state.pendingLogoData = nil
                state.errorMessage = nil
                return .none

            case .updateButtonTapped:
                guard state.isSaveEnabled else { return .none }
                state.isSaving = true
                state.errorMessage = nil
                let serverURL = state.serverURL
                let filesClient = filesClient
                let name = state.trimmedName
                let pendingLogo = state.pendingLogoData
                let currentLogoPath = state.branding.appLogoUrl
                let save = Effect<Action>.run { send in
                    try await send(.saveResponse(apiResult {
                        let logoPath: String = if let pendingLogo {
                            try await filesClient.uploadServerLogo(serverURL, pendingLogo)
                        } else {
                            currentLogoPath
                        }
                        return try await filesClient.updateBranding(serverURL, name, logoPath)
                    }))
                }
                .cancellable(id: CancelID.save, cancelInFlight: true)
                return .merge(.cancel(id: CancelID.load), save)

            case let .saveResponse(.success(branding)):
                state.isSaving = false
                state.branding = branding
                state.nameDraft = branding.appName
                state.pendingLogoData = nil
                state.$sharedBranding.withLock { $0 = branding }
                return .none

            case let .saveResponse(.failure(error)):
                state.isSaving = false
                state.errorMessage = error.userMessage
                return .none
            }
        }
    }
}
