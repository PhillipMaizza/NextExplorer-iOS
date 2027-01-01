import CoreModels
import DesignSystem
import FilesSupport
import Foundation
import Localization

/// A share's facts worded once for the iOS share page and the Mac inspector.
@MainActor
public struct SharedShareFacts {
    let share: Share
    public let notice: ShareExpiryNotice?
    let dateFormat: DateDisplayFormat

    public init(share: Share, notice: ShareExpiryNotice?, dateFormat: DateDisplayFormat) {
        self.share = share
        self.notice = notice
        self.dateFormat = dateFormat
    }

    public var isExpired: Bool {
        notice == .expired
    }

    public var password: String {
        share.hasPassword ? L10n.Common.on : L10n.Common.off
    }

    public var expiresTitle: String {
        isExpired ? L10n.Shared.metaExpired : L10n.Shared.metaExpires
    }

    /// The date, with the day countdown beside it inside the warning window.
    public var expires: String {
        guard let expiresAt = share.expiresAt else { return L10n.Common.never }
        let date = dateFormat.string(from: expiresAt)
        if case let .daysLeft(days) = notice {
            return L10n.Shared.statusStep(date, L10n.Shared.daysLeft(days))
        }
        return date
    }

    public var expiresStyle: Typography.TextStyle {
        Self.style(for: notice)
    }

    public var label: String {
        share.trimmedLabel ?? L10n.Common.none
    }

    public var created: String {
        dateFormat.string(from: share.createdAt)
    }

    public var lastOpened: String {
        Self.lastOpened(share.lastAccessedAt)
    }

    public var lastOpenedShort: String {
        share.lastAccessedAt.map(OfflineRelativeTime.shortString(from:)) ?? L10n.Common.never
    }

    public var downloads: String {
        share.downloadCount.formatted()
    }

    public var linkModeTitle: String {
        share.isDirectory ? L10n.Shared.folderLinkOpensAs : L10n.Shared.fileLinkOpensAs
    }

    /// Under the facts of an expired share: when it stopped and how to bring it back.
    public var expiredNote: String? {
        guard isExpired, let expiresAt = share.expiresAt else { return nil }
        return L10n.Shared.expiredFooter(dateFormat.string(from: expiresAt))
    }

    /// Red once expired, the warning colour inside the countdown window.
    public static func style(for notice: ShareExpiryNotice?) -> Typography.TextStyle {
        switch notice {
        case .expired: .error
        case .daysLeft: .warning
        case nil: .secondary
        }
    }

    public static func lastOpened(_ date: Date?) -> String {
        date.map(OfflineRelativeTime.string(from:)) ?? L10n.Common.never
    }
}
