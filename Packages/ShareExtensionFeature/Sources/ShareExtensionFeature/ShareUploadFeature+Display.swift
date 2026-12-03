import DesignSystem
import Localization

extension ShareUploadFeature.Phase {
    var cancelTitle: String {
        self == .started ? L10n.Common.close : L10n.Common.cancel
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
