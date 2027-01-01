enum PlayerChromeStage: Equatable, CaseIterable, Sendable {
    case controlsShown
    case controlsHidden
    /// libvlc runs its own HTTP stack, which can't present a TLS client certificate, so a server
    /// behind mTLS would just drop the stream. Say so up front instead of a generic failure.
    case blockedByClientCertificate

    var isBlockedByClientCertificate: Bool {
        self == .blockedByClientCertificate
    }

    var areControlsVisible: Bool {
        self == .controlsShown
    }

    mutating func toggleControls() {
        switch self {
        case .controlsShown: self = .controlsHidden
        case .controlsHidden: self = .controlsShown
        case .blockedByClientCertificate: break
        }
    }

    mutating func streamChecked(isBlocked: Bool) {
        if isBlocked {
            self = .blockedByClientCertificate
        } else if self == .blockedByClientCertificate {
            self = .controlsShown
        }
    }

    mutating func playbackChanged() {
        if self == .controlsHidden {
            self = .controlsShown
        }
    }
}
