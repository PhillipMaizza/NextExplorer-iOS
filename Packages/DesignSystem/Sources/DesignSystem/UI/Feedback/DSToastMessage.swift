import SwiftUI

/// A brief message overlaid at the bottom of the screen: either a self dismissing warning
/// (e.g. "Unsupported file type") or a persistent progress indicator (e.g. "Extracting…")
/// that stays until whoever's driving it clears the binding themselves.
public struct DSToastMessage: Equatable, Identifiable {
    public let id: String
    let icon: Image?
    let text: String
    let detail: String?
    let tint: Color
    /// Progress and transfer toasts stay until their owner clears them; a success plays a success
    /// haptic where a warning or failure plays an error one.
    let kind: Kind
    /// An optional trailing action button (e.g. "Open"). Not part of `Equatable`, so a closure
    /// here doesn't need to conform.
    let actionTitle: String?
    let action: (() -> Void)?
    let transfer: Transfer?
    let presentation: Presentation

    enum Kind {
        case warning, success, failure, briefFailure, progress, transfer
    }

    var isPersistent: Bool {
        kind == .progress || kind == .transfer
    }

    var dismissDelay: Duration? {
        switch kind {
        case .progress, .transfer, .failure: nil
        case .success, .warning, .briefFailure: hasAction ? Self.actionDelay : Self.confirmationDelay
        }
    }

    private var hasAction: Bool {
        actionTitle != nil && action != nil
    }

    enum Presentation {
        case standard, notice
    }

    public enum NoticeStyle {
        case success, warning, failure

        var kind: Kind {
            switch self {
            case .success: .success
            case .warning: .warning
            case .failure: .failure
            }
        }

        var icon: Image {
            switch self {
            case .success: IconKit.checkmarkCircleFill
            case .warning: DSNote.Kind.warning.icon
            case .failure: IconKit.errorFill
            }
        }

        var tint: Color {
            switch self {
            case .success: .positiveText
            case .warning: DSNote.Kind.warning.tint
            case .failure: .negativeText
            }
        }
    }

    var cardTint: Color {
        tint == .accentText || tint == .accentText ? .accent : tint
    }

    var phoneIcon: Image? {
        switch kind {
        case .failure, .briefFailure: IconKit.error
        case .success, .warning, .progress, .transfer: icon
        }
    }

    var hasSeveralLines: Bool {
        transfer != nil || (detail != nil && hasAction) || detail?.contains(where: \.isNewline) == true
    }

    var isSuccess: Bool {
        kind == .success
    }

    public struct Transfer {
        public enum Phase: Equatable {
            case running
            case finished
        }

        let phase: Phase
        let fraction: Double?
        let fileName: String?
        let timeLeft: String?
        let cancelTitle: String
        let cancel: () -> Void

        public struct Progress {
            let fraction: Double?
            let fileName: String?
            let timeLeft: String?

            public init(fraction: Double?, fileName: String?, timeLeft: String?) {
                self.fraction = fraction
                self.fileName = fileName
                self.timeLeft = timeLeft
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
            self.cancelTitle = cancelTitle
            self.cancel = cancel
        }
    }

    public static func briefFailure(
        _ text: String,
        detail: String? = nil,
        id: String = UUID().uuidString
    ) -> DSToastMessage {
        DSToastMessage(.briefFailure, id: id, icon: IconKit.errorFill, text: text, detail: detail, tint: .negativeText)
    }

    /// A persistent progress toast: no auto dismiss timer at all, since there's no fixed
    /// duration for e.g. an archive extract/compress to know in advance. Stays until the
    /// caller's own state (driving the binding) clears it.
    public static func progress(_ text: String) -> DSToastMessage {
        // Keyed by its text, not a fresh id: callers rebuild it from state on every render, and a new
        // id each time would restart the presenter swap forever. With no timer, reuse is harmless.
        DSToastMessage(.progress, id: progressIDPrefix + text, icon: nil, text: text, tint: .tertiaryText)
    }

    public static func downloading(
        _ text: String,
        actionTitle: String,
        id: String,
        action: @escaping () -> Void
    ) -> DSToastMessage {
        DSToastMessage(
            .success,
            id: id,
            icon: IconKit.download,
            text: text,
            tint: .tertiaryText,
            actionTitle: actionTitle,
            action: action
        )
    }

    /// A brief, auto dismissing success confirmation (e.g. "Saved to Documents"). `actionTitle`/
    /// `action` add a trailing button (e.g. "Open"): omit both for a plain confirmation.
    public static func success(
        _ text: String,
        detail: String? = nil,
        actionTitle: String? = nil,
        id: String = UUID().uuidString,
        action: (() -> Void)? = nil
    ) -> DSToastMessage {
        DSToastMessage(
            .success,
            id: id,
            icon: IconKit.checkmarkCircleFill,
            text: text,
            detail: detail,
            tint: .positiveText,
            actionTitle: actionTitle,
            action: action
        )
    }

    public static func notice(
        _ title: String,
        reason: String?,
        style: NoticeStyle,
        actionTitle: String? = nil,
        id: String = UUID().uuidString,
        action: (() -> Void)? = nil
    ) -> DSToastMessage {
        DSToastMessage(
            style.kind,
            id: id,
            icon: style.icon,
            text: title,
            detail: reason,
            tint: style.tint,
            actionTitle: actionTitle,
            action: action,
            presentation: .notice
        )
    }

    /// A brief, auto dismissing failure toast (warning icon in `.negativeText`) with an
    /// optional trailing action: e.g. "Retry" on a copy/move that didn't go through.
    public static func failure(
        _ text: String,
        detail: String? = nil,
        actionTitle: String? = nil,
        id: String = UUID().uuidString,
        action: (() -> Void)? = nil
    ) -> DSToastMessage {
        DSToastMessage(
            .failure,
            id: id,
            icon: IconKit.errorFill,
            text: text,
            detail: detail,
            tint: .negativeText,
            actionTitle: actionTitle,
            action: action
        )
    }

    public static func staged(
        _ text: String,
        detail: String,
        icon: Image,
        actionTitle: String,
        action: (() -> Void)?
    ) -> DSToastMessage {
        DSToastMessage(
            .success,
            id: text,
            icon: icon,
            text: text,
            detail: detail,
            tint: .accentText,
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
            .transfer,
            id: id,
            icon: icon,
            text: text,
            tint: .accentText,
            actionTitle: action?.title,
            action: action?.run,
            transfer: transfer
        )
    }

    private init(
        _ kind: Kind,
        // A fresh id per instance, not derived from `text`: `.task(id:)` below only restarts
        // the auto dismiss timer when `id` changes, so two identical text toasts triggered
        // back to back (e.g. tapping two different unsupported files in a row) need distinct
        // ids or the second tap's toast silently inherits whatever time was left on the
        // first one's timer instead of a fresh window.
        id: String = UUID().uuidString,
        icon: Image?,
        text: String,
        detail: String? = nil,
        tint: Color,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil,
        transfer: Transfer? = nil,
        presentation: Presentation = .standard
    ) {
        self.kind = kind
        self.id = id
        self.icon = icon
        self.text = text
        self.detail = detail
        self.tint = tint
        self.actionTitle = actionTitle
        self.action = action
        self.transfer = transfer
        self.presentation = presentation
    }

    private static let progressIDPrefix = "progress:"
    static let autoDismissDelay: Duration = .seconds(4.5)
    static let confirmationDelay: Duration = .seconds(4)
    static let actionDelay: Duration = .seconds(10)

    public static func == (lhs: DSToastMessage, rhs: DSToastMessage) -> Bool {
        lhs.id == rhs.id && lhs.text == rhs.text && lhs.detail == rhs.detail
            && lhs.presentation == rhs.presentation
            && lhs.transfer?.fraction == rhs.transfer?.fraction
            && lhs.transfer?.fileName == rhs.transfer?.fileName
            && lhs.transfer?.timeLeft == rhs.transfer?.timeLeft
            && lhs.transfer?.phase == rhs.transfer?.phase
    }
}
