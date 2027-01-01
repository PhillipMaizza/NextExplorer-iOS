import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Foundation
import Localization
import NXTFoundation
import SampleData
import SwiftUI

struct AdminOnlyGuide: View {
    let message: String

    var body: some View {
        EmptyGuide(title: L10n.Common.unavailableTitle, isEmbedded: true) {
            EmptyGuideTile(icon: IconKit.lock, tone: .negative)
        } detail: {
            GuideBody(message)
        }
    }
}

/// The scrolling page every admin settings screen shares: a subtitle, the page's own cards, an
/// optional error, and a spinner over a first load that has nothing to show yet.
struct ServerSettingsPage<Content: View>: View {
    let title: String
    let subtitle: String
    let unavailableMessage: String
    let isUnavailable: Bool
    /// A failure of the first load: with nothing loaded the form would only show defaults, so the
    /// page shows this and a retry instead of it.
    var failureMessage: String?
    /// A failure that leaves the loaded page usable, such as a save that was refused.
    let errorMessage: String?
    var errorTitle: String? = L10n.Common.saveFailedTitle
    let isLoadingFirstTime: Bool
    /// A save is under way. The form is held still so what the admin typed is not overwritten by
    /// the server's answer.
    var isBusy = false
    var onRefresh: (() -> Void)?
    var isRefreshing = false
    let onAppear: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        scrollingContent
            .backgroundGradient(bottomEdge: .faded)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if let onRefresh, !isUnavailable {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(action: onRefresh) {
                            IconKit.retry.foregroundStyle(Color.primaryDS)
                        }
                        .disabled(isRefreshing)
                        .accessibilityLabel(L10n.VersionedFiles.refresh)
                    }
                    if #available(iOS 26.0, macOS 26.0, *) {
                        ToolbarSpacer(.fixed, placement: .topBarTrailing)
                    }
                }
                if !isUnavailable {
                    ToolbarItem(placement: .topBarTrailing) {
                        InfoSheetButton(title: title, message: subtitle)
                    }
                }
            }
            .onAppear(perform: onAppear)
    }

    private var scrollingContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ServerSettingsMetrics.contentSpacing) {
                if isUnavailable {
                    AdminOnlyGuide(message: unavailableMessage)
                } else if let failureMessage {
                    EmptyGuide(title: L10n.Common.loadFailedTitle, isEmbedded: true) {
                        EmptyGuideTile(icon: IconKit.error, tone: .negative)
                    } detail: {
                        GuideBody(failureMessage)
                    } actions: {
                        GuideButton(L10n.Common.retry, action: onAppear)
                    }
                } else {
                    if let errorMessage {
                        DSNote(
                            errorMessage,
                            kind: .error,
                            title: errorTitle
                        )
                    }
                    if isLoadingFirstTime {
                        VStack(alignment: .leading, spacing: ServerSettingsMetrics.contentSpacing) {
                            content
                        }
                        .skeletonPage()
                    } else {
                        content
                            .disabled(isBusy)
                    }
                }
            }
            .padding(.horizontal, ServerSettingsMetrics.horizontalPadding)
            .padding(.vertical, ServerSettingsMetrics.contentSpacing)
        }
        .guideAlignment(isGuideShown: isUnavailable || failureMessage != nil)
    }
}

struct RefusedTag: View {
    var body: some View {
        DSChip(text: L10n.ActivityLog.refusedSuffix.localizedCapitalized, tone: .red)
            .fixedSize()
    }
}

/// Which ends of a row list sit at the edge of the card around it.
enum FlushEdges {
    case none
    case top
    case bottom
    case both

    var isTopFlush: Bool {
        self == .top || self == .both
    }

    var isBottomFlush: Bool {
        self == .bottom || self == .both
    }
}

/// Rows kept flush with the edges of the card they start or end. Each row carries its own vertical
/// padding, so without this the first or last would sit a row's padding deeper than every other
/// piece of content in the card. An end that touches other content is left alone, so the rows keep
/// their breathing room from it.
struct FlushRows<Content: View>: View {
    var edges: FlushEdges = .none
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            content
        }
        .padding(.top, edges.isTopFlush ? -ServerSettingsMetrics.choiceRowVerticalPadding : 0)
        .padding(.bottom, edges.isBottomFlush ? -ServerSettingsMetrics.choiceRowVerticalPadding : 0)
    }
}

/// A row that opens a menu of options, for a list too long to show as radio rows. Laid out like
/// `DSRadioRow`, with the current value on the left and an up down chevron on the right, and meant to
/// stand alone in its own card.
struct ChoiceMenuRow<Selection: Hashable, Options: View>: View {
    @Binding var selection: Selection
    let valueTitle: String
    @ViewBuilder let options: Options

    var body: some View {
        FlushRows(edges: .both) {
            Menu {
                Picker(selection: $selection) {
                    options
                } label: {
                    EmptyView()
                }
                .pickerStyle(.inline)
            } label: {
                HStack(spacing: ServerSettingsMetrics.choiceRowSpacing) {
                    Text(valueTitle).type(.body2(.regular), style: .primaryOnSurface)
                    Spacer(minLength: ServerSettingsMetrics.choiceRowSpacing)
                    IconKit.chevronUpDown
                        .foregroundStyle(Color.secondaryDS)
                }
                .padding(.vertical, ServerSettingsMetrics.choiceRowVerticalPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(DSPressableButtonStyle())
        }
    }
}

/// Choice rows with a divider between each: one option to pick, or several to tick.
struct ChoiceRowList<Item: Hashable>: View {
    let items: [Item]
    let title: (Item) -> String
    var subtitle: (Item) -> String? = { _ in nil }
    var isMonospaced = false
    let isSelected: (Item) -> Bool
    var mark = DSSelectionIndicator.Mark.radio
    var isDisabled = false
    var edges: FlushEdges = .none
    let onSelect: (Item) -> Void

    var body: some View {
        FlushRows(edges: edges) {
            ForEach(Array(items.enumerated()), id: \.element) { index, item in
                if index > 0 {
                    Divider()
                }
                DSRadioRow(
                    title: title(item),
                    subtitle: subtitle(item),
                    mark: mark,
                    isMonospaced: isMonospaced,
                    isSelected: isSelected(item),
                    action: { onSelect(item) }
                )
                .disabled(isDisabled)
            }
        }
    }
}

#Preview("Settings page") {
    NavigationStack {
        ServerSettingsPage(
            title: "Thumbnails",
            subtitle: "Previews the server builds for images.",
            unavailableMessage: "Only admins can change this.",
            isUnavailable: false,
            errorMessage: ServerSettingsPreview.errorMessage,
            isLoadingFirstTime: false,
            onAppear: {}
        ) {
            Text("Page cards")
        }
    }
}

#Preview("Choice rows") {
    ChoiceRowList(
        items: ["Original", "Compressed"],
        title: \.self,
        isSelected: { $0 == "Original" },
        onSelect: { _ in }
    )
    .padding()
}
