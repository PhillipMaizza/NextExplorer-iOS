import DesignSystem
import Localization

extension ShareUploadFeature.Phase {
    var cancelTitle: String {
        self == .started ? L10n.Common.close : L10n.Common.cancel
    }

    var problemMessage: String? {
        switch self {
        case .signedOut: L10n.ShareUpload.signedOut
        case .locked: L10n.ShareUpload.locked
        case .sessionUnreadable: L10n.ShareUpload.sessionUnreadable
        case .nothingToUpload: L10n.ShareUpload.nothingToUpload
        case .failed: L10n.ShareUpload.failed
        case .certificateRequired: L10n.ShareUpload.certificateRequired
        case .certificateRejected: L10n.ShareUpload.certificateRejected
        case .loading, .checking, .ready, .preparing, .handingOff, .partiallyPrepared, .started: nil
        }
    }
}

extension ShareUploadFeature.State {
    var subtitle: String? {
        switch phase {
        case .ready: L10n.ShareUpload.itemCount(itemCount)
        case .checking: L10n.ShareUpload.checking(serverName)
        case .preparing, .handingOff: L10n.ShareUpload.preparing(preparingStep, preparingTotal)
        case .partiallyPrepared: L10n.ShareUpload.readyCount(stagedCount)
        case .loading, .started, .signedOut, .locked, .sessionUnreadable, .nothingToUpload, .failed,
             .certificateRequired, .certificateRejected: nil
        }
    }

    var destinationLabel: String {
        destination.isEmpty ? L10n.ShareUpload.folderChoose : destination
    }

    var destinationStyle: Typography.TextStyle {
        destination.isEmpty ? .secondary : .primaryOnSurface
    }

    var folderButtonTitle: String {
        destination.isEmpty ? L10n.ShareUpload.folderChoose : L10n.Common.change
    }
}
