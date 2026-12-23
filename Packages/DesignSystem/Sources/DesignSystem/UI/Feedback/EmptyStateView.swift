import Localization
import SwiftUI

public struct GuideNote: Equatable, Sendable {
    public let kind: DSNote.Kind
    public let title: String
    public let text: String

    public init(kind: DSNote.Kind, title: String, text: String) {
        self.kind = kind
        self.title = title
        self.text = text
    }
}

/// The icon and message placeholder shown across the app for load error, empty and no
/// search results states. Pass `retry` for the error case, since an empty error list often
/// can't be pulled to refresh and needs its own button. `BrowseContentView`'s no search
/// results state composes this with its own trailing "Search everywhere" content instead.
public struct EmptyStateView: View {
    let icon: Image
    let message: String
    var note: GuideNote?
    var isEmbedded: Bool
    var retry: (() -> Void)?

    public init(
        icon: Image,
        message: String,
        note: GuideNote? = nil,
        isEmbedded: Bool = false,
        retry: (() -> Void)? = nil
    ) {
        self.icon = icon
        self.message = message
        self.note = note
        self.isEmbedded = isEmbedded
        self.retry = retry
    }

    private var isCard: Bool {
        #if os(iOS)
            isEmbedded
        #else
            false
        #endif
    }

    public var body: some View {
        let parts = Self.headlineAndDetail(message)
        EmptyGuide(title: parts.headline, isEmbedded: isCard) {
            EmptyGuideTile(icon: icon, tone: retry == nil ? .accent : .negative)
        } detail: {
            if let detail = parts.detail {
                GuideBody(detail)
            }
            if let note {
                DSNote(note.text, kind: note.kind, title: note.title)
                    .frame(maxWidth: Self.embeddedWidth, alignment: .leading)
            }
            if let retry {
                GuideButton(L10n.Common.retry, action: retry)
                    .padding(.top, .space4)
            }
        }
        .frame(maxWidth: isCard ? Self.embeddedWidth : nil)
        .padding(.horizontal, isCard ? .space16 : 0)
    }

    private static let embeddedWidth: CGFloat = 420

    public nonisolated static func headlineAndDetail(_ message: String) -> (headline: String, detail: String?) {
        guard let end = message.range(of: ". ") else {
            return (message.hasSuffix(".") ? String(message.dropLast()) : message, nil)
        }
        let detail = message[end.upperBound...].trimmingCharacters(in: .whitespaces)
        return (String(message[..<end.lowerBound]), detail.isEmpty ? nil : detail)
    }
}

#Preview("Error") {
    EmptyStateView(icon: IconKit.error, message: "Couldn't reach the server.", retry: {})
}

#Preview("Error with a cause") {
    EmptyStateView(
        icon: IconKit.error,
        message: "Couldn't reach the server.",
        note: GuideNote(kind: .error, title: "No answer", text: "nextexplorer.example.com didn't respond."),
        retry: {}
    )
}

#Preview("No items") {
    EmptyStateView(icon: IconKit.folder, message: "This folder is empty.")
}

#Preview("No search results") {
    EmptyStateView(icon: IconKit.search, message: "No matches for \u{201C}vacation\u{201D}.")
}

#Preview("Long message wraps and centers") {
    EmptyStateView(
        icon: IconKit.star,
        message: "Star folders in Browse to see them here. This message is intentionally long to exercise multiline centering."
    )
}
