import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Foundation
import Localization
import NXTFoundation
import SampleData
import SwiftUI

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
    var errorTitle = L10n.Common.saveFailedTitle
    var showsErrorInInfo = false
    let isLoadingFirstTime: Bool
    /// A save is under way. The form is held still so what the admin typed is not overwritten by
    /// the server's answer.
    var isBusy = false
    var onRetry: (() -> Void)?
    var onRefresh: (() -> Void)?
    var isRefreshing = false
    let onAppear: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        FirstLoadGate(isLoading: isLoadingFirstTime) {
            scrollingContent
        }
        .backgroundGradient(bottomEdge: .faded)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if let onRefresh {
                    Button(action: onRefresh) {
                        IconKit.retry.foregroundStyle(Color.primaryDS)
                    }
                    .disabled(isRefreshing)
                    .accessibilityLabel(L10n.VersionedFiles.refresh)
                }
                InfoSheetButton(
                    title: title,
                    message: showsErrorInInfo
                        ? [subtitle, errorMessage].compactMap { $0 }.joined(separator: "\n\n")
                        : subtitle
                )
            }
        }
        .onAppear(perform: onAppear)
    }

    private var scrollingContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ServerSettingsMetrics.contentSpacing) {
                if isUnavailable {
                    EmptyGuide(title: L10n.Common.unavailableTitle, isEmbedded: true) {
                        EmptyGuideTile(icon: IconKit.lock, tone: .negative)
                    } detail: {
                        GuideBody(unavailableMessage)
                    }
                } else if let failureMessage {
                    EmptyGuide(title: L10n.Common.loadFailedTitle, isEmbedded: true) {
                        EmptyGuideTile(icon: IconKit.error, tone: .negative)
                    } detail: {
                        GuideBody(failureMessage)
                        GuideButton(L10n.Common.retry, action: onAppear)
                            .padding(.top, .space4)
                    }
                } else {
                    if let errorMessage, !showsErrorInInfo {
                        DSNote(
                            errorMessage,
                            kind: .error,
                            title: errorTitle,
                            actionTitle: onRetry == nil ? nil : L10n.Common.retry,
                            actionStyle: .link,
                            action: { onRetry?() }
                        )
                    }
                    content
                        .disabled(isBusy)
                }
            }
            .padding(.horizontal, ServerSettingsMetrics.horizontalPadding)
            .padding(.vertical, ServerSettingsMetrics.contentSpacing)
        }
    }
}

/// The small red tag the shares list puts beside an expired link, for a line that was refused.
struct RefusedTag: View {
    var body: some View {
        Text(L10n.ActivityLog.refusedSuffix.uppercased())
            .type(.caption(.semibold), style: .error)
            .padding(.horizontal, ServerSettingsMetrics.tagHorizontalPadding)
            .padding(.vertical, ServerSettingsMetrics.tagVerticalPadding)
            .background(
                RoundedRectangle(cornerRadius: .radiusXSmall)
                    .fill(Color.negative.opacity(ServerSettingsMetrics.tagFillOpacity))
            )
            .fixedSize()
            .accessibilityLabel(L10n.ActivityLog.refusedSuffix)
    }
}

/// How a choice row shows it is selected: a radio button when exactly one option applies (as in
/// the sort sheet), a circled check when several can.
enum ChoiceIndicator {
    case radio
    case check
}

/// A row with its title on the left and a selection indicator on the right, laid out like the sort
/// sheet's rows. The selected row's title is semibold.
struct ChoiceRow: View {
    let title: String
    var subtitle: String?
    var isMonospaced = false
    let isSelected: Bool
    var indicator: ChoiceIndicator = .radio
    var isDisabled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: ServerSettingsMetrics.choiceRowSpacing) {
                VStack(alignment: .leading, spacing: .space2) {
                    // A monospaced face reads larger than the proportional one at the same size, so
                    // paths take the next size down to sit level with the rest of the screen.
                    Text(title)
                        .type(
                            isMonospaced
                                ? .body3(isSelected ? .semibold : .regular)
                                : .body2(isSelected ? .semibold : .regular),
                            style: .primaryOnSurface
                        )
                        .monospaced(isMonospaced)
                    if let subtitle {
                        Text(subtitle).type(.body3(.regular), style: .tertiary)
                    }
                }
                Spacer(minLength: ServerSettingsMetrics.choiceRowSpacing)
                indicatorView
            }
            .padding(.vertical, ServerSettingsMetrics.choiceRowVerticalPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(DSPressableButtonStyle())
        .disabled(isDisabled)
        .settingsDimmed(isDisabled)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .animation(DSMotion.stateFade, value: isSelected)
        .hapticFeedback(.selection, trigger: isSelected)
    }

    private var indicatorView: some View {
        ZStack {
            IconKit.radioUnselected
                .resizable()
                .foregroundStyle(Color.secondaryDS)
                .opacity(isSelected ? 0 : 1)
            (indicator == .radio ? IconKit.radioSelected : IconKit.checkmarkCircleFill)
                .resizable()
                .symbolRenderingMode(.palette)
                .foregroundStyle(indicator == .radio ? Color.accent : Color.onAccent, Color.accent)
                .opacity(isSelected ? 1 : 0)
        }
        .frame(width: ServerSettingsMetrics.indicatorSize, height: ServerSettingsMetrics.indicatorSize)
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
/// `ChoiceRow`, with the current value on the left and an up down chevron on the right, and meant to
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
    var indicator: ChoiceIndicator = .radio
    var isDisabled = false
    var edges: FlushEdges = .none
    let onSelect: (Item) -> Void

    var body: some View {
        FlushRows(edges: edges) {
            ForEach(Array(items.enumerated()), id: \.element) { index, item in
                if index > 0 {
                    Divider()
                }
                ChoiceRow(
                    title: title(item),
                    subtitle: subtitle(item),
                    isMonospaced: isMonospaced,
                    isSelected: isSelected(item),
                    indicator: indicator,
                    isDisabled: isDisabled,
                    action: { onSelect(item) }
                )
            }
        }
    }
}

/// A labelled number field with its help line, for the admin forms that take a count or a size.
struct SettingsNumberField: View {
    let title: String
    var showsTitle = true
    var help: String?
    var placeholder: String?
    var defaultValue: Int?
    @Binding var text: String
    var keyboard: UIKeyboardType = .numberPad

    var body: some View {
        VStack(alignment: .leading, spacing: ServerSettingsMetrics.rowSpacing) {
            if showsTitle {
                DSFieldLabel(title)
            }
            DSTextField(
                title,
                text: $text,
                prompt: (defaultValue.map { String($0) } ?? placeholder).map { Text($0) }
            )
            .keyboardType(keyboard)
            .autocorrectionDisabled()
            .environment(\.hasOuterFieldLabel, true)
            if let help {
                Text(help).type(.body3(.regular), style: .tertiary)
            }
            if let defaultValue {
                Text(L10n.Common.defaultValue(String(defaultValue))).type(.body3(.regular), style: .tertiary)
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
    VStack(spacing: 0) {
        ChoiceRow(title: "Original", subtitle: "Keep every version", isSelected: true) {}
        ChoiceRow(title: "Compressed", isSelected: false, indicator: .check) {}
        ChoiceRow(title: "Unavailable", isSelected: false, isDisabled: true) {}
        RefusedTag()
    }
    .padding()
}

struct FirstLoadGate<Content: View>: View {
    let isLoading: Bool
    @ViewBuilder let content: Content

    var body: some View {
        if isLoading {
            DSSpinner()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            content
        }
    }
}
