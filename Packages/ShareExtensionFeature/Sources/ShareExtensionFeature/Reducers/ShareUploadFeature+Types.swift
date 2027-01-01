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
            case .upload: .uploadTapped
            case .uploadReady: .uploadReadyTapped
            case .retryFailed, .retry: .retryTapped
            case .openApp: .openAppTapped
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
