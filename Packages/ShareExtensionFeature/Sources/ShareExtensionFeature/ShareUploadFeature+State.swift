import AuthClient
import CoreModels
import Foundation
import Localization

public extension ShareUploadFeature.State {
    var startedMessage: String {
        deferredCount > 0 ? L10n.ShareUpload.startedDeferred : L10n.ShareUpload.started
    }

    var canUpload: Bool {
        phase == .ready && credentials != nil && !destination.isEmpty && names.allSatisfy(\.isAcceptable)
    }

    var canEditNames: Bool {
        [.checking, .ready].contains(phase)
    }

    var shouldShowNames: Bool {
        !names.isEmpty && canEditNames && !shouldUploadWithoutAsking
    }

    var renames: [Int: String] {
        Dictionary(uniqueKeysWithValues: names.enumerated().compactMap { index, name in
            name.isEdited ? (index, name.trimmed) : nil
        })
    }

    var accountName: String {
        credentials.map(Self.name(for:)) ?? ""
    }

    var serverName: String {
        credentials.map { $0.serverBaseURL.host() ?? $0.serverBaseURL.absoluteString } ?? ""
    }

    var canChooseAccount: Bool {
        accounts.count > 1 && [.checking, .ready, .signedOut, .locked, .certificateRequired, .certificateRejected]
            .contains(phase)
    }

    var preparationFraction: Double {
        guard preparingTotal > 0 else { return 0 }
        return min(1, (Double(progress.completed) + progress.fraction) / Double(preparingTotal))
    }

    var shouldShowDetails: Bool {
        [.checking, .ready, .preparing, .handingOff, .started, .partiallyPrepared, .failed].contains(phase)
    }

    var isWorking: Bool {
        [.checking, .preparing, .handingOff].contains(phase)
    }

    var preparingStep: Int {
        min(progress.completed + 1, preparingTotal)
    }

    func primaryAction(canOpenApp: Bool) -> ShareUploadFeature.Control? {
        switch phase {
        case .checking, .ready, .preparing, .handingOff: .upload
        case .partiallyPrepared: .uploadReady
        case .failed: .retry
        case .signedOut, .locked, .sessionUnreadable, .certificateRequired, .certificateRejected:
            canOpenApp ? .openApp : nil
        case .loading, .nothingToUpload, .started: nil
        }
    }

    func secondaryAction(canOpenApp: Bool) -> ShareUploadFeature.Control? {
        switch phase {
        case .partiallyPrepared: .retryFailed
        case .signedOut, .locked, .sessionUnreadable, .certificateRequired, .certificateRejected:
            canOpenApp ? .retry : nil
        case .loading, .checking, .nothingToUpload, .ready, .preparing, .handingOff, .started, .failed: nil
        }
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
