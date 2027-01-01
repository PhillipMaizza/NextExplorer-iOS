import DesignSystem
import SwiftUI

/// List vs grid layout for a file listing tab, persisted per tab via `@AppStorage`. Shared so
/// Favorites, Downloads (and any future listing tab) don't each redeclare the same two cases.
public enum FileListViewMode: String {
    case list, grid

    public var toggled: FileListViewMode {
        switch self {
        case .list: .grid
        case .grid: .list
        }
    }
}

/// The grid geometry every file listing shares (Browse, Favorites, Offline), so the numbers live in
/// one place instead of a `private enum Constants` copy per view.
public enum FileGridMetrics {
    /// Between columns, and between folder cards.
    static let spacing: CGFloat = .space12
    /// Between rows of files: a little more than between columns, since each tile ends in text.
    static let rowSpacing: CGFloat = .space16
    public static let margin: CGFloat = .space16
    public static let sectionSpacing: CGFloat = .space24
    public static let headerSpacing: CGFloat = .space8
    /// What a grid holds decides its columns: both follow the grid size, folder cards a step roomier.
    public enum Content {
        case files
        case folders

        var rowSpacing: CGFloat {
            switch self {
            case .files: FileGridMetrics.rowSpacing
            case .folders: FileGridMetrics.spacing
            }
        }
    }

    static func columns(for content: Content, size: ThumbnailSize, isCompact: Bool) -> [GridItem] {
        switch (content, isCompact) {
        case (.files, true):
            Array(repeating: GridItem(.flexible(), spacing: spacing, alignment: .top), count: size.columnCount)
        case (.folders, true):
            Array(repeating: GridItem(.flexible(), spacing: spacing, alignment: .top), count: size.folderColumnCount)
        case (.files, false):
            [GridItem(.adaptive(minimum: size.minimumColumnWidth), spacing: spacing, alignment: .top)]
        case (.folders, false):
            [GridItem(.adaptive(minimum: size.minimumFolderColumnWidth), spacing: spacing, alignment: .top)]
        }
    }
}

/// The shared shell for one row in a multiselect file listing (Favorites, Downloads): the
/// leading selection glyph while selecting, the pressable button, the grouped card background, the
/// `.isSelected` trait, and the first/last separator suppression that makes the group read as one
/// card. Callers supply the row content plus the feature specific swipes and context menu; the
/// shell owns nothing feature specific, so both tabs' rows collapse to one implementation.
public struct SelectableListRow<Content: View, LeadingSwipe: View, TrailingSwipe: View, Menu: View>: View {
    /// What a finger slide in select mode knows this row by (see `dragToSelect`).
    private let selectionID: String
    private let isSelecting: Bool
    private let isSelected: Bool
    private let isFirst: Bool
    private let isLast: Bool
    private let onTap: () -> Void
    private let content: Content
    private let leadingSwipe: LeadingSwipe
    private let trailingSwipe: TrailingSwipe
    private let menu: Menu

    public init(
        selectionID: String,
        isSelecting: Bool,
        isSelected: Bool,
        isFirst: Bool,
        isLast: Bool,
        onTap: @escaping () -> Void,
        @ViewBuilder content: () -> Content,
        @ViewBuilder leadingSwipe: () -> LeadingSwipe = { EmptyView() },
        @ViewBuilder trailingSwipe: () -> TrailingSwipe = { EmptyView() },
        @ViewBuilder contextMenu: () -> Menu = { EmptyView() }
    ) {
        self.selectionID = selectionID
        self.isSelecting = isSelecting
        self.isSelected = isSelected
        self.isFirst = isFirst
        self.isLast = isLast
        self.onTap = onTap
        self.content = content()
        self.leadingSwipe = leadingSwipe()
        self.trailingSwipe = trailingSwipe()
        menu = contextMenu()
    }

    public var body: some View {
        Button(action: onTap) {
            content
                .dsListSelection(isSelecting: isSelecting, isSelected: isSelected)
                .dragSelectable(id: selectionID)
        }
        .buttonStyle(DSPressableButtonStyle())
        .accessibilityAddTraits(isSelecting && isSelected ? [.isSelected] : [])
        .listRowBackground(Color.backgroundSecondary)
        .contextMenu { menu }
        .swipeActions(edge: .leading) { leadingSwipe }
        .swipeActions(edge: .trailing) { trailingSwipe }
        .listRowSeparator(isFirst ? .hidden : .visible, edges: .top)
        .listRowSeparator(isLast ? .hidden : .visible, edges: .bottom)
    }
}

/// The grid tile counterpart to `SelectableListRow`: the same tap, selection and context
/// menu behavior, laid out as a `dsGridTile`.
public struct SelectableGridCell<Content: View, Menu: View>: View {
    private let selectionID: String
    private let isSelecting: Bool
    private let isSelected: Bool
    private let onTap: () -> Void
    private let content: Content
    private let menu: Menu

    public init(
        selectionID: String,
        isSelecting: Bool,
        isSelected: Bool,
        onTap: @escaping () -> Void,
        @ViewBuilder content: () -> Content,
        @ViewBuilder contextMenu: () -> Menu = { EmptyView() }
    ) {
        self.selectionID = selectionID
        self.isSelecting = isSelecting
        self.isSelected = isSelected
        self.onTap = onTap
        self.content = content()
        menu = contextMenu()
    }

    public var body: some View {
        Button(action: onTap) {
            content
                .dsGridTile(isSelecting: isSelecting, isSelected: isSelected)
                .dragSelectable(id: selectionID)
        }
        .buttonStyle(DSPressableButtonStyle())
        .contextMenu { menu }
    }
}

public extension BrowseBreadcrumbBarMetrics {
    /// Every Browse mode but grid is the table, which needs no breadcrumb bar: the top bar carries
    /// the back button and the pane header the path. An iPhone relies on the back button's history menu.
    static func isShown(browseViewModeRaw: String) -> Bool {
        #if os(macOS)
            browseViewModeRaw == FileListViewMode.grid.rawValue
        #else
            false
        #endif
    }
}

public extension View {
    func gridMargin() -> some View {
        modifier(GridMargin())
    }
}

private struct GridMargin: ViewModifier {
    @Environment(\.isRegularLayout) private var isRegularLayout

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, isRegularLayout ? PaneInset.sectionHeader : FileGridMetrics.margin)
            .padding(.vertical, FileGridMetrics.margin)
    }
}
