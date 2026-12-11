import CoreModels
import DesignSystem
import Localization
import SwiftUI

enum BrowseTableMetrics {
    static let iconSize: CGFloat = .size20
    static let tileSize: CGFloat = .size32
    static let tileRadius: CGFloat = .radiusSmall
    static let thumbnailMaxPixels: CGFloat = .size96
    static let playGlyphSize: CGFloat = 10
    static let playGlyphShadow: CGFloat = 1
    static let badgeSize: CGFloat = .iconXSmall
    static let cutRowOpacity: Double = .opacityHalf
    static let nameColumnMinWidth: CGFloat = 220
    static let nameColumnCompactWidth: CGFloat = 120
    static let dateColumnWidth: CGFloat = 160
    static let sizeColumnWidth: CGFloat = 90
    static let kindColumnWidth: CGFloat = 90
    static let listLocationColumnMinWidth: CGFloat = 200
    static let searchNameColumnMinWidth: CGFloat = 260
    static let searchLocationColumnMinWidth: CGFloat = 160
}

struct BrowseTableColumns: Equatable {
    private enum Column {
        case date
        case size
        case kind
    }

    private let fit: TableColumnFit<Column>

    init(width: CGFloat) {
        fit = TableColumnFit(
            width: width,
            nameWidth: BrowseTableMetrics.nameColumnMinWidth,
            spacing: RegularTableMetrics.columnSpacing,
            byPriority: [
                (.date, BrowseTableMetrics.dateColumnWidth),
                (.size, BrowseTableMetrics.sizeColumnWidth),
                (.kind, BrowseTableMetrics.kindColumnWidth),
            ]
        )
    }

    var showsDate: Bool {
        fit.shows(.date)
    }

    var showsSize: Bool {
        fit.shows(.size)
    }

    var showsKind: Bool {
        fit.shows(.kind)
    }

    var visible: [BrowseColumn] {
        BrowseColumn.allCases.filter { column in
            switch column {
            case .name: true
            case .date: showsDate
            case .size: showsSize
            case .kind: showsKind
            }
        }
    }
}

extension FileItem {
    static var personalSpaceRow: FileItem {
        FileItem(
            name: PersonalSpace.rootPath,
            path: "",
            dateModified: .distantPast,
            size: 0,
            kind: FileItem.directoryKind
        )
    }
}

enum BrowseColumn: Hashable, CaseIterable {
    case name, date, size, kind

    var title: String {
        sortOption.title
    }

    var sortOption: BrowseFeature.SortOption {
        switch self {
        case .name: .name
        case .date: .dateModified
        case .size: .size
        case .kind: .kind
        }
    }

    init(_ option: BrowseFeature.SortOption) {
        switch option {
        case .name: self = .name
        case .dateModified: self = .date
        case .size: self = .size
        case .kind: self = .kind
        }
    }

    #if os(iOS)
        var regularWidth: RegularTableWidth {
            switch self {
            case .name: .flexible(min: BrowseTableMetrics.nameColumnCompactWidth)
            case .date: .fixed(BrowseTableMetrics.dateColumnWidth)
            case .size: .fixed(BrowseTableMetrics.sizeColumnWidth)
            case .kind: .fixed(BrowseTableMetrics.kindColumnWidth)
            }
        }
    #endif
}

extension View {
    func measuredTableWidth(_ width: Binding<CGFloat>) -> some View {
        frame(minWidth: .zero, maxWidth: .infinity)
            .onGeometryChange(for: CGFloat.self, of: \.size.width) { width.wrappedValue = $0 }
    }

    func openShortcut(isEnabled: Bool, open: @escaping () -> Void) -> some View {
        modifier(OpenShortcut(isEnabled: isEnabled, open: open))
    }
}

private final class OpenAction {
    var run: () -> Void = {}
}

private struct OpenShortcut: ViewModifier {
    let isEnabled: Bool
    let open: () -> Void
    @State private var action = OpenAction()

    func body(content: Content) -> some View {
        action.run = open
        return content.background {
            Button(L10n.Browse.open) { action.run() }
                .keyboardShortcut(.downArrow, modifiers: .command)
                .disabled(!isEnabled)
                .opacity(0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}
