public extension ShareUploadFeature {
    enum Entry: Equatable, Sendable {
        case ask
        case direct
        case defaultFolderUnavailable
    }

    enum Control: Equatable, Sendable {
        case upload
        case uploadReady
        case retryFailed
        case retry
        case openApp

        var action: Action {
            switch self {
            case .upload: .uploadButtonTapped
            case .uploadReady: .uploadReadyButtonTapped
            case .retryFailed, .retry: .retryButtonTapped
            case .openApp: .openAppButtonTapped
            }
        }
    }

    struct UploadFailure: Error, Equatable {}

    enum ConnectionCheck: Equatable, Sendable {
        case usable
        case signedOut
        case certificateRequired
        case certificateRejected
    }

    enum DefaultFolderCheck: Equatable, Sendable {
        case usable
        case unavailable
        case signedOut
    }
}
