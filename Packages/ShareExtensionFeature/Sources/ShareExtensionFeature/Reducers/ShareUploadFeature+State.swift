import AuthClient
import CoreModels
import Foundation
import Localization

extension ShareUploadFeature.State {
    var startedMessage: String {
        deferredCount > 0 ? L10n.ShareUpload.startedDeferred : L10n.ShareUpload.started
    }

    var canUpload: Bool {
        phase == .ready && credentials != nil && !destination.isEmpty && names.allSatisfy(\.isAcceptable)
    }

    var canEditNames: Bool {
        phase.allowsNameEdit
    }

    var shouldShowNames: Bool {
        !names.isEmpty && canEditNames && entry != .direct
    }

    var renames: [Int: String] {
        Dictionary(uniqueKeysWithValues: names.enumerated().compactMap { index, name in
            name.isEdited ? (index, name.trimmed) : nil
        })
    }

    var accountName: String {
        credentials.map(Self.name(for:)) ?? ""
    }

    var accountDisplayName: String {
        credentials.flatMap {
            AccountSummary.name(fullName: $0.displayName, username: $0.username, email: $0.email)
        } ?? serverName
    }

    var serverName: String {
        credentials.map { $0.serverBaseURL.host() ?? $0.serverBaseURL.absoluteString } ?? ""
    }

    var canChooseAccount: Bool {
        accounts.count > 1 && phase.allowsAccountChoice
    }

    var preparationFraction: Double {
        guard preparingTotal > 0 else { return 0 }
        return min(1, (Double(progress.completed) + progress.fraction) / Double(preparingTotal))
    }

    var preparationProgress: Double? {
        let fraction = preparationFraction
        return fraction > 0 && fraction < 1 ? fraction : nil
    }

    var shouldShowDetails: Bool {
        phase.showsDetails
    }

    var isWorking: Bool {
        phase.isWorking
    }

    var preparingStep: Int {
        min(progress.completed + 1, preparingTotal)
    }

    var confirmControl: ShareUploadFeature.Control? {
        switch phase {
        case .checking, .ready, .preparing, .handingOff: .upload
        case .partiallyPrepared: .uploadReady
        case .failed: .retry
        case .signedOut, .locked, .sessionUnreadable, .certificateRequired, .certificateRejected, .serverRefused:
            canOpenApp ? .openApp : nil
        case .loading, .nothingToUpload, .started: nil
        }
    }

    var retryControl: ShareUploadFeature.Control? {
        switch phase {
        case .partiallyPrepared: .retryFailed
        case .signedOut, .locked, .sessionUnreadable, .certificateRequired, .certificateRejected, .serverRefused:
            canOpenApp ? .retry : nil
        case .loading, .checking, .nothingToUpload, .ready, .preparing, .handingOff, .started, .failed: nil
        }
    }

    var hasActions: Bool {
        confirmControl != nil || retryControl != nil
    }

    var isConfirmControlEnabled: Bool {
        confirmControl != .upload || canUpload
    }

    var showsPreparationProgress: Bool {
        phase == .preparing || phase == .handingOff
    }

    var showsFailureList: Bool {
        !failures.isEmpty && (phase == .partiallyPrepared || phase == .failed)
    }

    var showsLivePhotoNote: Bool {
        livePhotoCount > 0 && (phase == .ready || phase == .checking)
    }

    var showsAccountSection: Bool {
        credentials != nil && (canChooseAccount || shouldShowDetails)
    }

    var showsFolderSection: Bool {
        credentials != nil && shouldShowDetails
    }

    var namesTitle: String {
        names.count == 1 ? L10n.ShareUpload.nameLabel : L10n.ShareUpload.namesLabel
    }

    static func name(for credentials: SessionCredentials) -> String {
        let host = credentials.serverBaseURL.serverHost
        guard let name = AccountSummary.name(
            fullName: credentials.displayName,
            username: credentials.username,
            email: credentials.email
        ) else {
            return host
        }
        return L10n.ShareUpload.accountSummary(name, host)
    }
}

extension ShareUploadFeature.Phase {
    var allowsNameEdit: Bool {
        switch self {
        case .checking, .ready: true
        case .loading, .signedOut, .locked, .sessionUnreadable, .nothingToUpload, .preparing, .handingOff,
             .partiallyPrepared, .started, .failed, .certificateRequired, .certificateRejected, .serverRefused: false
        }
    }

    var allowsAccountChoice: Bool {
        switch self {
        case .checking, .ready, .signedOut, .locked, .certificateRequired, .certificateRejected, .serverRefused: true
        case .loading, .sessionUnreadable, .nothingToUpload, .preparing, .handingOff, .partiallyPrepared,
             .started, .failed: false
        }
    }

    var showsDetails: Bool {
        switch self {
        case .checking, .ready, .preparing, .handingOff, .started, .partiallyPrepared, .failed: true
        case .loading, .signedOut, .locked, .sessionUnreadable, .nothingToUpload, .certificateRequired,
             .certificateRejected, .serverRefused: false
        }
    }

    var isWorking: Bool {
        switch self {
        case .checking, .preparing, .handingOff: true
        case .loading, .signedOut, .locked, .sessionUnreadable, .nothingToUpload, .ready, .partiallyPrepared,
             .started, .failed, .certificateRequired, .certificateRejected, .serverRefused: false
        }
    }
}
