import CoreModels
import DesignSystem
import FilesSupport
import FolderPickerFeature
import Localization
import SwiftUI

/// What the search on screen has not covered, under its results, as the web client says it:
/// a term too short for the server, a search stopped at its time limit, or a full first page
/// with Show More to widen it.
struct SearchStatusFooter: View {
    let message: String?
    let canShowMore: Bool
    let onShowMore: () -> Void
    /// Set when the search is inside a folder and can be widened to everywhere.
    var onSearchEverywhere: (() -> Void)?
    var searchQuery = ""
    /// Set when the search could not answer: asks again.
    var onRetry: (() -> Void)?

    #if os(iOS)
        @Environment(\.isRegularLayout) private var isRegularLayout
    #endif

    var body: some View {
        #if os(macOS)
            HStack(spacing: .space8) {
                if let message {
                    Text(message)
                        .type(.body3(.regular), style: .secondary)
                        .lineLimit(2)
                }
                Spacer(minLength: .space8)
                if canShowMore {
                    Button(L10n.Browse.searchShowMore, action: onShowMore)
                        .buttonStyle(.ds(.secondary, size: .small))
                }
                if let onSearchEverywhere {
                    Button(L10n.Browse.searchEverywhere, action: onSearchEverywhere)
                        .buttonStyle(.ds(.secondary, size: .small))
                }
                if let onRetry {
                    Button(L10n.Common.retry, action: onRetry)
                        .buttonStyle(.ds(.secondary, size: .small))
                }
            }
            .padding(.horizontal, .space12)
            .padding(.vertical, .space8)
        #else
            VStack(alignment: .leading, spacing: .space12) {
                if let onRetry, let message {
                    DSNote(
                        message,
                        kind: .error,
                        actionTitle: L10n.Common.retry,
                        actionStyle: isRegularLayout ? .button : .link,
                        action: onRetry
                    )
                } else if let message {
                    if isRegularLayout {
                        HuggingNote(message: message)
                    } else {
                        DSNote(message, kind: .info)
                    }
                }
                if canShowMore {
                    GuideButton(L10n.Browse.searchShowMore, role: .secondary, action: onShowMore)
                }
                if onRetry == nil, let onSearchEverywhere {
                    searchEverywhereCard(action: onSearchEverywhere)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, isRegularLayout ? .space8 : .space16)
            .padding(.vertical, .space12)
        #endif
    }

    #if os(iOS)
        private func searchEverywhereCard(action: @escaping () -> Void) -> some View {
            Button(action: action) {
                HStack(spacing: .space12) {
                    EmptyGuideTile(icon: IconKit.search, size: .size32)
                    VStack(alignment: .leading, spacing: .space2) {
                        Text(L10n.Browse.searchEverywhereTitle)
                            .type(.body2(.semibold), style: .primaryOnSurface)
                        Text(L10n.Browse.searchEverywhereSubtitle(searchQuery))
                            .type(.body3(.regular), style: .secondary)
                            .lineLimit(2)
                    }
                    Spacer(minLength: .space8)
                    DSChevron()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, .space16)
                .padding(.vertical, .space12)
                .background(
                    Color.backgroundSecondary,
                    in: RoundedRectangle(cornerRadius: .radiusCard, style: .continuous)
                )
            }
            .buttonStyle(DSPressableButtonStyle())
        }
    #endif

    /// The footer's text for the search on screen, `nil` when the answer is the whole truth. A
    /// failure comes first: the results above it are not this term's full answer.
    static func message(failure: String? = nil, isTooShort: Bool, shortfall: SearchShortfall?) -> String? {
        if let failure {
            return failure
        }
        if isTooShort {
            return tooShortMessage
        }
        return shortfall?.message
    }

    static func isTooShortNoteInHeader(isRegular: Bool) -> Bool {
        #if os(iOS)
            isRegular
        #else
            false
        #endif
    }

    static var tooShortMessage: String {
        SearchHint.tooShort
    }
}

struct HuggingNote: View {
    let message: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            DSNote(message, kind: .info).fixedSize()
            DSNote(message, kind: .info)
        }
    }
}

struct SearchTooShortHeaderNote: View {
    var body: some View {
        HuggingNote(message: SearchStatusFooter.tooShortMessage)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, PaneInset.sectionHeader)
            .padding(.bottom, .space12)
            .transition(.opacity)
    }
}

#Preview("Too short, under the chips") {
    SearchTooShortHeaderNote()
        .previewCanvasWidth(.sheet)
}

#Preview("Too short") {
    SearchStatusFooter(message: SearchStatusFooter.tooShortMessage, canShowMore: false, onShowMore: {})
        .previewCanvasWidth(.sheet)
}

#Preview("First page") {
    SearchStatusFooter(
        message: SearchStatusFooter.message(isTooShort: false, shortfall: .firstOnly(count: 100)) ?? "",
        canShowMore: true,
        onShowMore: {}
    )
    .previewCanvasWidth(.sheet)
}

#Preview("Failed") {
    SearchStatusFooter(
        message: SearchStatusFooter.message(failure: L10n.Browse.searchFailed, isTooShort: false, shortfall: nil),
        canShowMore: false,
        onShowMore: {},
        onRetry: {}
    )
    .previewCanvasWidth(.sheet)
}

#Preview("Stopped early") {
    SearchStatusFooter(
        message: SearchStatusFooter.message(isTooShort: false, shortfall: .stoppedEarly) ?? "",
        canShowMore: false,
        onShowMore: {}
    )
    .previewCanvasWidth(.sheet)
}
