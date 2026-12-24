import CoreModels
import DesignSystem
import Localization
import SwiftUI

private typealias Metrics = PickerMetrics

struct PickerFolderRow: Identifiable {
    let id: String
    let title: String
    let subtitle: String?
    let glyph: Image
    let isActive: Bool

    init(
        id: String,
        title: String,
        subtitle: String? = nil,
        glyph: Image = IconKit.folderFill,
        isActive: Bool = false
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.glyph = glyph
        self.isActive = isActive
    }

    static func sidebarRecent(_ path: String, directoryPath: String) -> Self {
        Self(
            id: path,
            title: PersonalSpace.folderTitle(path),
            glyph: path == PersonalSpace.rootPath ? IconKit.person : IconKit.folderFill,
            isActive: path == directoryPath
        )
    }

    static func sidebarLocation(_ location: FileItem, activeLocation: String?) -> Self {
        Self(
            id: location.id,
            title: PersonalSpace.displayName(forSegment: location.name, isFirstSegment: true),
            glyph: location.id == PersonalSpace.rootPath ? IconKit.person : IconKit.folderFill,
            isActive: location.id == activeLocation
        )
    }
}

struct RegularPickerRow: Identifiable {
    let id: String
    let name: String
    let detail: String?
    let isDirectory: Bool
    let showsChevron: Bool
    var glyph = IconKit.folderFill
}

public struct PickerSidebar: View {
    let recentRows: [PickerFolderRow]
    let locationRows: [PickerFolderRow]
    let onRecent: (String) -> Void
    let onLocation: (String) -> Void
    let rowHeight: CGFloat
    let tileSize: CGFloat

    init(
        recentRows: [PickerFolderRow],
        locationRows: [PickerFolderRow],
        rowHeight: CGFloat = PickerMetrics.rowHeight,
        tileSize: CGFloat = PickerMetrics.tileSize,
        onRecent: @escaping (String) -> Void,
        onLocation: @escaping (String) -> Void
    ) {
        self.rowHeight = rowHeight
        self.tileSize = tileSize
        self.recentRows = recentRows
        self.locationRows = locationRows
        self.onRecent = onRecent
        self.onLocation = onLocation
    }

    public init(
        recents: [String],
        locations: [FileItem],
        activeLocation: String?,
        directoryPath: String,
        rowHeight: CGFloat = PickerMetrics.rowHeight,
        tileSize: CGFloat = PickerMetrics.tileSize,
        onRecent: @escaping (String) -> Void,
        onLocation: @escaping (String) -> Void
    ) {
        self.init(
            recentRows: recents.map { .sidebarRecent($0, directoryPath: directoryPath) },
            locationRows: locations.map { .sidebarLocation($0, activeLocation: activeLocation) },
            rowHeight: rowHeight,
            tileSize: tileSize,
            onRecent: onRecent,
            onLocation: onLocation
        )
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: .space2) {
                if !recentRows.isEmpty {
                    heading(L10n.Browse.destinationPickerRecent)
                    ForEach(recentRows) { recent in
                        row(recent) { onRecent(recent.id) }
                    }
                }
                if !locationRows.isEmpty {
                    heading(L10n.Browse.destinationPickerLocations)
                        .padding(.top, recentRows.isEmpty ? .zero : Metrics.sectionGap)
                    ForEach(locationRows) { location in
                        row(location) { onLocation(location.id) }
                    }
                }
            }
            .padding(.vertical, .space8)
            .padding(.horizontal, .space16)
        }
        .frame(width: Metrics.sidebarWidth)
        .background(Color.regularRow)
    }

    private func heading(_ title: String) -> some View {
        Group {
            #if os(macOS)
                Text(title).type(.caption(.semibold), style: .secondary)
            #else
                DSFieldLabel(title)
            #endif
        }
        .padding(.horizontal, .space8)
        .padding(.top, .space4)
        .padding(.bottom, .space2)
        .accessibilityAddTraits(.isHeader)
    }

    private func row(_ row: PickerFolderRow, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            PickerRow(
                name: row.title,
                detail: nil,
                isDirectory: true,
                showsChevron: false,
                isSelected: row.isActive,
                glyph: row.glyph,
                tileSize: tileSize
            )
            .padding(.horizontal, .space8)
            .frame(height: rowHeight)
            .background(
                RoundedRectangle(cornerRadius: .radiusSmall, style: .continuous)
                    .fill(row.isActive ? Color.regularSelection : .clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(row.isActive ? .isSelected : [])
    }
}

#Preview("Picker sidebar") {
    PickerSidebar(
        recentRows: [.sidebarRecent(SampleName.documents, directoryPath: SampleName.documents)],
        locationRows: [.sidebarLocation(DestinationPickerFeature.personalSpaceFolder, activeLocation: nil)],
        onRecent: { _ in },
        onLocation: { _ in }
    )
    .frame(height: 240)
}
