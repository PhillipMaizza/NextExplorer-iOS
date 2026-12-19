import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSettings
import Foundation
import NXTFoundation

/// Editing one favorite's name, icon and colour via `PATCH /api/favorites/:id`, mirroring
/// the web client's `FavoriteEditDialog.vue`. Presented as a sheet from the Favorites tab;
/// the path itself is fixed and shown read only.
@Reducer
public struct FavoriteEditFeature {
    public enum IconStyle: String, Equatable, Sendable, CaseIterable {
        case outline, solid
    }

    public enum Page: Equatable, Sendable {
        case form
        case iconPicker
    }

    /// Semantic name field error; the view maps it to `L10n`.
    enum NameError: Equatable, Sendable {
        case empty
    }

    @ObservableState
    public struct State: Equatable, Identifiable {
        let serverURL: URL
        let favorite: Favorite
        var nameDraft: String
        var iconDraft: String
        var iconStyleDraft: IconStyle
        var colorDraft: String?
        var phase = DataPhase.idle
        var page = Page.form

        public var id: Favorite.ID {
            favorite.id
        }

        init(serverURL: URL, favorite: Favorite) {
            self.serverURL = serverURL
            self.favorite = favorite
            // Seeded from the resolved display name (folder name when no label is set) so the
            // field is never empty on open and a save always keeps a real name.
            nameDraft = favorite.displayName
            iconDraft = FavoriteIcon.bareName(favorite.icon) ?? FavoriteIcon.fallbackName
            iconStyleDraft = FavoriteIcon.isFilled(favorite.icon) ? .solid : .outline
            colorDraft = favorite.color
        }

        var trimmedName: String {
            nameDraft.trimmed
        }

        var nameError: NameError? {
            trimmedName.isEmpty ? .empty : nil
        }

        var iconToken: String {
            FavoriteIcon.token(name: iconDraft, filled: iconStyleDraft == .solid)
        }

        private var originalIcon: String {
            FavoriteIcon.token(
                name: FavoriteIcon.bareName(favorite.icon) ?? FavoriteIcon.fallbackName,
                filled: FavoriteIcon.isFilled(favorite.icon)
            )
        }

        var isDirty: Bool {
            trimmedName != favorite.displayName
                || iconToken != originalIcon
                || !FavoriteColor.matches(colorDraft, favorite.color)
        }

        var isSaveEnabled: Bool {
            isDirty && nameError == nil && !isSaving
        }

        var isSaving: Bool {
            phase == .loading
        }

        var errorMessage: String? {
            phase.errorMessage
        }

        mutating func clearError() {
            if errorMessage != nil {
                phase = .idle
            }
        }
    }

    public enum Action: Equatable, Sendable {
        case nameChanged(String)
        case iconSelected(String)
        case iconStyleSelected(IconStyle)
        case colorSelected(String?)
        case iconPickerOpened
        case iconPickerClosed
        case saveButtonTapped
        case saveResponse(Result<Favorite, FilesClientError>)
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case updated(Favorite)
        }
    }

    @Dependency(\.filesClient) var filesClient

    private enum CancelID { case save }

    init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .nameChanged(value):
                state.nameDraft = value
                state.clearError()
                return .none

            case let .iconSelected(icon):
                state.iconDraft = icon
                state.clearError()
                state.page = .form
                return .none

            case .iconPickerOpened:
                state.page = .iconPicker
                return .none

            case .iconPickerClosed:
                state.page = .form
                return .none

            case let .iconStyleSelected(style):
                state.iconStyleDraft = style
                state.clearError()
                return .none

            case let .colorSelected(color):
                state.colorDraft = color
                state.clearError()
                return .none

            case .saveButtonTapped:
                guard state.isSaveEnabled else { return .none }
                state.phase = .loading
                let serverURL = state.serverURL
                let id = state.favorite.id
                let label = state.trimmedName == state.favorite.folderName ? nil : state.trimmedName
                let icon = state.iconToken
                let color = state.colorDraft
                let filesClient = filesClient
                return .run { send in
                    try await send(.saveResponse(apiResult {
                        try await filesClient.updateFavorite(serverURL, id, label, icon, color)
                    }))
                }
                .cancellable(id: CancelID.save, cancelInFlight: true)

            case let .saveResponse(.success(favorite)):
                state.phase = .idle
                return .send(.delegate(.updated(favorite)))

            case let .saveResponse(.failure(error)):
                state.phase = .failed(error.userMessage)
                return .none

            case .delegate:
                return .none
            }
        }
    }
}
