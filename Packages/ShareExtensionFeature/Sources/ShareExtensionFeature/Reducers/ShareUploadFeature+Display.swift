import DesignSystem
import Localization
import NXTFoundation

extension ShareUploadFeature.Phase {
    var cancelTitle: String {
        switch self {
        case .started: L10n.Common.close
        case .loading, .checking, .signedOut, .locked, .sessionUnreadable, .nothingToUpload, .ready, .preparing,
             .handingOff, .partiallyPrepared, .failed, .certificateRequired, .certificateRejected, .serverRefused:
            L10n.Common.cancel
        }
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
        case let .serverRefused(problem): problem.message
        case .loading, .checking, .ready, .preparing, .handingOff, .partiallyPrepared, .started: nil
        }
    }

    var problemNoteText: String? {
        problemMessage?.sentencePerLine
    }
}

extension ShareUploadFeature.State {
    var subtitle: String? {
        switch phase {
        case .ready: L10n.Browse.fileCount(itemCount)
        case .checking: L10n.ShareUpload.checking(serverName)
        case .preparing, .handingOff: L10n.ShareUpload.preparing(preparingStep, preparingTotal)
        case .partiallyPrepared: readyText
        case .loading, .started, .signedOut, .locked, .sessionUnreadable, .nothingToUpload, .failed,
             .certificateRequired, .certificateRejected, .serverRefused: nil
        }
    }

    var readyText: String {
        L10n.ShareUpload.readyCount(itemCount - failures.count, itemCount)
    }

    var unreachableMessage: String? {
        phase == .ready && connection == .unreachable ? L10n.ShareUpload.unreachable(serverName) : nil
    }

    var destinationLabel: String {
        destination.isEmpty ? L10n.ShareUpload.folderChoose : PathTrail.text(destination)
    }

    var destinationStyle: Typography.TextStyle {
        destination.isEmpty ? .secondary : .primaryOnSurface
    }

    var folderButtonTitle: String {
        destination.isEmpty ? L10n.ShareUpload.folderChoose : L10n.Common.change
    }
}

extension ShareUploadFeature.ServerCertificateProblem {
    var message: String {
        switch self {
        case .notTrusted: L10n.Error.serverCertificateNotTrusted
        case .changed: L10n.Error.serverCertificateChanged
        }
    }
}
