import Foundation

public enum SettingsFormPhase: Equatable, Sendable {
    case idle
    case loading
    case loaded
    case failed(String)
    case unavailable
    case saving

    var isSaving: Bool {
        self == .saving
    }

    var isUnavailable: Bool {
        self == .unavailable
    }

    var errorMessage: String? {
        if case let .failed(message) = self {
            return message
        }
        return nil
    }

    mutating func loadFailed(_ message: String) {
        switch self {
        case .idle, .loading, .loaded, .failed: self = .failed(message)
        case .unavailable, .saving: break
        }
    }

    mutating func beginReload() {
        switch self {
        case .idle, .loading, .failed: self = .loading
        case .loaded, .unavailable, .saving: break
        }
    }
}
