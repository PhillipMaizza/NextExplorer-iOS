import DesignSystem
import Localization
import SwiftUI

public struct SkeletonEntry: Hashable, Sendable {
    public init(name: String, isDirectory: Bool = false, subtitle: String? = nil, secondLine: String? = nil) {
        self.name = name

        self.isDirectory = isDirectory

        self.subtitle = subtitle

        self.secondLine = secondLine
    }

    let name: String
    var isDirectory = false
    var subtitle: String?
    var secondLine: String?

    public static func text(_ count: Int) -> String {
        String(repeating: "M", count: count)
    }
}

/// Redacted `FileRowView` stand ins that sit in the same `List` as the real rows: never a separate
/// scroll container, which fights the navigation bar's large title. The shine is suppressed under
/// Reduce Motion.
public struct SkeletonFileRows: View {
    public init(entries: [SkeletonEntry]) {
        self.entries = entries
    }

    let entries: [SkeletonEntry]

    public var body: some View {
        ForEach(Array(entries.enumerated()), id: \.offset) { index, entry in
            FileRowView(
                name: entry.name,
                isDirectory: entry.isDirectory,
                subtitle: entry.subtitle,
                lineLabel: entry.secondLine,
                kind: entry.isDirectory ? nil : ""
            )
            .skeletonRow(isFirst: index == 0)
            .listRowBackground(Color.backgroundSecondary)
        }
    }
}

public struct SkeletonGridCells: View {
    public init(entries: [SkeletonEntry]) {
        self.entries = entries
    }

    let entries: [SkeletonEntry]

    public var body: some View {
        ForEach(Array(entries.enumerated()), id: \.offset) { index, entry in
            GridCellView(
                name: entry.name,
                isDirectory: entry.isDirectory,
                kind: entry.isDirectory ? nil : "",
                subtitle: entry.subtitle
            )
            .dsGridTile()
            .skeletonRow(isFirst: index == 0)
        }
    }
}

public struct SkeletonGridSection<Cells: View>: View {
    private let title: String
    private let cells: () -> Cells

    public init(_ title: String, @ViewBuilder cells: @escaping () -> Cells) {
        self.title = title
        self.cells = cells
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: FileGridMetrics.headerSpacing) {
            DSFieldLabel(title)
                .redacted(reason: .placeholder)
                .glowing()
                .accessibilityHidden(true)
            cells()
        }
    }
}

public extension View {
    func skeletonRow(isFirst: Bool = true) -> some View {
        redacted(reason: .placeholder)
            .glowing()
            .allowsHitTesting(false)
            .spokenAsLoading(isFirst: isFirst)
    }

    func skeletonPage() -> some View {
        redacted(reason: .placeholder)
            .allowsHitTesting(false)
            .spokenAsLoading()
    }
}

extension View {
    func spokenAsLoading(isFirst: Bool = true) -> some View {
        accessibilityElement(children: .ignore)
            .accessibilityLabel(L10n.Common.loading)
            .accessibilityAddTraits(.updatesFrequently)
            .accessibilityHidden(!isFirst)
    }
}

#Preview("Folder rows") {
    List {
        SkeletonFileRows(entries: [6, 12, 4].map { SkeletonEntry(name: SkeletonEntry.text($0), isDirectory: true) })
    }
}

#Preview("File rows") {
    List {
        SkeletonFileRows(entries: [8, 13, 6].map { SkeletonEntry(
            name: SkeletonEntry.text($0),
            subtitle: SkeletonEntry.text(9)
        ) })
    }
}

#Preview("Grid cells") {
    ScrollView {
        FileGrid {
            SkeletonGridCells(entries: [6, 12, 4, 9].map { SkeletonEntry(name: SkeletonEntry.text($0)) })
        }
    }
}
