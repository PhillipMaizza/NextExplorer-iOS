import SwiftUI

/// A brief message overlaid at the bottom of the screen: either a self dismissing warning
/// (e.g. "Unsupported file type") or a persistent progress indicator (e.g. "Extracting…")
/// that stays until whoever's driving it clears the binding themselves.
public struct DSToastMessage: Equatable, Identifiable {
    public let id: String
    public let icon: Image?
    public let text: String
    public let detail: String?
    public let tint: Color
    /// Progress and transfer toasts stay until their owner clears them; a success plays a success
    /// haptic where a warning or failure plays an error one.
    let kind: Kind
    /// An optional trailing action button (e.g. "Open"). Not part of `Equatable`, so a closure
    /// here doesn't need to conform.
    public let actionTitle: String?
    public let action: (() -> Void)?
    public let transfer: Transfer?

    enum Kind {
        case warning, success, failure, progress, transfer
    }

    public var isPersistent: Bool {
        kind == .progress || kind == .transfer
    }

    var isSuccess: Bool {
        kind == .success
    }

    public struct Transfer {
        public enum Phase: Equatable {
            case running
            case finished
        }

        public let phase: Phase
        public let fraction: Double?
        public let fileName: String?
        public let timeLeft: String?
        public let hasFailures: Bool
        public let cancelTitle: String
        public let cancel: () -> Void

        public struct Progress {
            let fraction: Double?
            let fileName: String?
            let timeLeft: String?
            let hasFailures: Bool

            public init(fraction: Double?, fileName: String?, timeLeft: String?, hasFailures: Bool = false) {
                self.fraction = fraction
                self.fileName = fileName
                self.timeLeft = timeLeft
                self.hasFailures = hasFailures
            }
        }

        public init(
            _ progress: Progress,
            phase: Phase = .running,
            cancelTitle: String,
            cancel: @escaping () -> Void
        ) {
            self.phase = phase
            fraction = progress.fraction
            fileName = progress.fileName
            timeLeft = progress.timeLeft
            hasFailures = progress.hasFailures
            self.cancelTitle = cancelTitle
            self.cancel = cancel
        }
    }

    /// A brief, auto dismissing warning style toast.
    public init(icon: Image, text: String) {
        // A fresh id per instance, not derived from `text`: `.task(id:)` below only restarts
        // the auto dismiss timer when `id` changes, so two identical text toasts triggered
        // back to back (e.g. tapping two different unsupported files in a row) need distinct
        // ids or the second tap's toast silently inherits whatever time was left on the
        // first one's timer instead of a fresh window.
        id = UUID().uuidString
        self.icon = icon
        self.text = text
        detail = nil
        tint = .negativeText
        kind = .warning
        actionTitle = nil
        action = nil
        transfer = nil
    }

    /// A persistent progress toast: no auto dismiss timer at all, since there's no fixed
    /// duration for e.g. an archive extract/compress to know in advance. Stays until the
    /// caller's own state (driving the binding) clears it.
    public static func progress(_ text: String) -> DSToastMessage {
        DSToastMessage(progressText: text)
    }

    /// A brief, auto dismissing success confirmation (e.g. "Saved to Documents"). `actionTitle`/
    /// `action` add a trailing button (e.g. "Open"): omit both for a plain confirmation.
    public static func success(
        _ text: String,
        detail: String? = nil,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil
    ) -> DSToastMessage {
        DSToastMessage(
            successText: text,
            detail: detail,
            actionTitle: actionTitle,
            action: action
        )
    }

    /// A brief, auto dismissing failure toast (warning icon in `.negativeText`) with an
    /// optional trailing action: e.g. "Retry" on a copy/move that didn't go through.
    public static func failure(
        _ text: String,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil
    ) -> DSToastMessage {
        DSToastMessage(
            failureText: text,
            actionTitle: actionTitle,
            action: action
        )
    }

    public static func transfer(
        _ text: String,
        id: String,
        icon: Image,
        transfer: Transfer,
        action: (title: String, run: () -> Void)? = nil
    ) -> DSToastMessage {
        DSToastMessage(
            transferText: text,
            id: id,
            icon: icon,
            actionTitle: action?.title,
            action: action?.run,
            transfer: transfer
        )
    }

    /// Keyed by its text, not a fresh id: callers rebuild it from state on every render, and a new
    /// id each time would restart the presenter swap forever. With no timer, reuse is harmless.
    private init(progressText: String) {
        id = Self.progressIDPrefix + progressText
        icon = nil
        text = progressText
        detail = nil
        tint = .tertiaryDS
        kind = .progress
        actionTitle = nil
        action = nil
        transfer = nil
    }

    private init(
        transferText: String,
        id: String,
        icon: Image,
        actionTitle: String?,
        action: (() -> Void)?,
        transfer: Transfer
    ) {
        self.id = id
        self.icon = icon
        text = transferText
        detail = nil
        tint = .accentText
        kind = .transfer
        self.actionTitle = actionTitle
        self.action = action
        self.transfer = transfer
    }

    private init(successText: String, detail: String?, actionTitle: String?, action: (() -> Void)?) {
        id = UUID().uuidString
        icon = IconKit.checkmarkCircleFill
        text = successText
        self.detail = detail
        tint = .positiveText
        kind = .success
        self.actionTitle = actionTitle
        self.action = action
        transfer = nil
    }

    private init(failureText: String, actionTitle: String?, action: (() -> Void)?) {
        id = UUID().uuidString
        icon = IconKit.errorFill
        text = failureText
        detail = nil
        tint = .negativeText
        kind = .failure
        self.actionTitle = actionTitle
        self.action = action
        transfer = nil
    }

    private static let progressIDPrefix = "progress:"
    static let autoDismissDelay: Duration = .seconds(4.5)

    public static func == (lhs: DSToastMessage, rhs: DSToastMessage) -> Bool {
        lhs.id == rhs.id && lhs.text == rhs.text && lhs.detail == rhs.detail
            && lhs.transfer?.fraction == rhs.transfer?.fraction
            && lhs.transfer?.fileName == rhs.transfer?.fileName
            && lhs.transfer?.timeLeft == rhs.transfer?.timeLeft
            && lhs.transfer?.hasFailures == rhs.transfer?.hasFailures
            && lhs.transfer?.phase == rhs.transfer?.phase
    }
}
