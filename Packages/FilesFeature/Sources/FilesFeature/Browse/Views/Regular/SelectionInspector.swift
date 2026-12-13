import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSettings
import FilesSupport
import Localization
import NXTFoundation
import SwiftUI

private enum Metrics {
    static let stackSize: CGFloat = .size72
    static let stackTile: CGFloat = 54
    static let stackStep: CGFloat = 9
    static let stackRing: CGFloat = .borderWidthStrong
    static let stackCornerFraction: CGFloat = .tileCornerRatio
    static let stackLimit = 3
    static let rowTile: CGFloat = .size24
    static let rowLimit = 50
}

struct SelectionInspector: View {
    let store: StoreOf<BrowseFeature>

    @AppStorage(AppStorageKeys.dateDisplayFormat) private var dateFormatRaw = DateDisplayFormat.system.rawValue

    var body: some View {
        let items = store.selectedItems
        let summary = store.selectionSummary
        let availability = store.selectionAvailability
        ScrollView {
            VStack(alignment: .leading, spacing: InspectorMetrics.sectionSpacing) {
                header(items, kinds: summary.kinds)
                InspectorQuickActions(
                    actions: quickActions(availability),
                    showsMore: SelectionMoreMenu.hasActions(availability, directoryPath: store.directoryPath)
                ) {
                    SelectionMoreMenu(store: store)
                }
                InspectorGroup {
                    if let total = summary.totalSize {
                        InspectorRow(L10n.FileInfo.rowTotalSize, total)
                    }
                    if let location = summary.location {
                        InspectorRow(L10n.FileInfo.rowWhere, location, icon: IconKit.folderFill)
                    }
                    InspectorRow(L10n.FileInfo.rowModified, modifiedRange(summary.modified), valueLineLimit: 2)
                }
                selectedList(items)
                Text(L10n.FileInfo.selectionFootnote)
                    .type(.caption(.regular), style: .secondary)
            }
            .padding(InspectorMetrics.padding)
        }
        .scrollIndicators(.never)
        .defaultScrollAnchor(.top)
    }

    private func header(_ items: [FileItem], kinds: String) -> some View {
        HStack(alignment: .top, spacing: .space16) {
            ZStack(alignment: .topLeading) {
                ForEach(Array(items.prefix(Metrics.stackLimit).enumerated()), id: \.element.id) { index, item in
                    ItemTile(kind: item.kind, isDirectory: item.isDirectory, size: Metrics.stackTile)
                        .background(
                            RoundedRectangle(
                                cornerRadius: Metrics.stackTile * Metrics.stackCornerFraction + Metrics.stackRing,
                                style: .continuous
                            )
                            .fill(Color.regularCard)
                            .padding(-Metrics.stackRing)
                        )
                        .offset(x: CGFloat(index) * Metrics.stackStep, y: CGFloat(index) * Metrics.stackStep)
                }
            }
            .frame(width: Metrics.stackSize, height: Metrics.stackSize, alignment: .topLeading)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: .space4) {
                Text(L10n.Shared.itemCount(items.count))
                    .type(.headline4)
                Text(kinds)
                    .type(.body3(.regular), style: .secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, .space4)
        }
    }

    private func quickActions(_ availability: SelectionActionsMenu.Availability) -> [InspectorQuickAction] {
        var actions: [InspectorQuickAction] = []
        if availability.canSave {
            actions.append(InspectorQuickAction(
                icon: MenuIcon.download.image,
                title: SaveActionStyle.title
            ) { store.send(.bulkDownloadButtonTapped) })
        }
        if availability.canFavorite {
            actions.append(InspectorQuickAction(
                icon: MenuIcon.favorite(isOn: availability.isAllFavorite).image,
                title: L10n.FileInfo.quickFavorite,
                isOn: availability.isAllFavorite,
                isEnabled: availability.hasLoadedFavorites
            ) { store.send(.bulkFavoriteButtonTapped) })
        }
        return actions
    }

    private func selectedList(_ items: [FileItem]) -> some View {
        VStack(alignment: .leading, spacing: .space8) {
            InspectorSectionHeader(title: L10n.FileInfo.sectionSelected)
            InspectorGroup {
                ForEach(items.prefix(Metrics.rowLimit)) { item in
                    HStack(spacing: .space8) {
                        ItemTile(kind: item.kind, isDirectory: item.isDirectory, size: Metrics.rowTile)
                        Text(item.name)
                            .type(.body3(.regular))
                            .foregroundStyle(Color.primaryDS)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer(minLength: .space8)
                        Text(FileSizeFormat.string(for: item, folderSize: store.folderSizes[item.id]))
                            .type(.body3(.regular), style: .secondary)
                            .monospacedDigit()
                            .fixedSize()
                    }
                    .frame(minHeight: InspectorMetrics.rowHeight)
                    .accessibilityElement(children: .combine)
                }
                if items.count > Metrics.rowLimit {
                    Text(L10n.FileInfo.moreSelected(items.count - Metrics.rowLimit))
                        .type(.body3(.regular), style: .secondary)
                        .frame(maxWidth: .infinity, minHeight: InspectorMetrics.rowHeight, alignment: .leading)
                }
            }
        }
    }

    private func modifiedRange(_ range: ClosedRange<Date>?) -> String {
        let format = DateDisplayFormat(rawValue: dateFormatRaw) ?? .system
        guard let range else { return L10n.Browse.noValue }
        let first = range.lowerBound
        let last = range.upperBound
        let start = format.string(from: first, includeTime: false)
        let end = format.string(from: last, includeTime: false)
        guard start != end else { return start }
        guard format == .system else { return L10n.FileInfo.dateRange(start, end) }
        return (first ..< last).formatted(.interval.day().month(.abbreviated).year())
    }
}

private struct SelectionMoreMenu: View {
    let store: StoreOf<BrowseFeature>

    static func hasActions(_ availability: SelectionActionsMenu.Availability, directoryPath: String) -> Bool {
        hasOfflineAction(availability) || hasOrganizeActions(availability, directoryPath: directoryPath)
            || availability.canDelete
    }

    private static func hasOfflineAction(_ availability: SelectionActionsMenu.Availability) -> Bool {
        availability.canKeepOffline && availability.offlineAction != nil
    }

    private static func hasOrganizeActions(
        _ availability: SelectionActionsMenu.Availability,
        directoryPath _: String
    ) -> Bool {
        availability.canDuplicate || availability.canMove || availability.canTransfer || availability.canCompress
    }

    var body: some View {
        let availability = store.selectionAvailability
        let hasOrganize = Self.hasOrganizeActions(availability, directoryPath: store.directoryPath)
        let offlineAction = Self.hasOfflineAction(availability) ? availability.offlineAction : nil
        if offlineAction == .add {
            ActionMenuButton(L10n.Browse.actionKeepOffline, icon: MenuIcon.keepOffline.image) {
                store.send(.bulkOfflineButtonTapped)
            }
            if hasOrganize || availability.canDelete {
                ActionMenuDivider()
            }
        }
        if availability.canDuplicate {
            ActionMenuButton(
                L10n.Browse.actionDuplicate,
                icon: MenuIcon.duplicate.image,
                accessory: .shortcut(MacMenuShortcut.duplicate)
            ) {
                store.send(.duplicateSelectionButtonTapped, animation: DSMotion.listDiff)
            }
        }
        if availability.canMove {
            ActionMenuButton(L10n.Browse.actionMoveTo, icon: MenuIcon.move.image) {
                store.send(.bulkMoveButtonTapped)
            }
        }
        if availability.canTransfer {
            ActionMenuButton(L10n.Browse.actionCopyTo, icon: MenuIcon.copyTo.image) {
                store.send(.copySelectionToButtonTapped)
            }
        }
        if availability.canCompress {
            ActionMenuButton(L10n.Browse.actionCompress, icon: MenuIcon.compress.image) {
                store.send(.compressSelectionButtonTapped)
            }
        }
        if offlineAction == .remove {
            if hasOrganize {
                ActionMenuDivider()
            }
            ActionMenuButton(
                L10n.Browse.actionRemoveFromOffline,
                icon: MenuIcon.keepOffline.image,
                isDestructive: true
            ) {
                store.send(.bulkOfflineButtonTapped)
            }
        }
        if availability.canDelete {
            if hasOrganize, offlineAction != .remove {
                ActionMenuDivider()
            }
            DeleteMenuButton(isTrashAvailable: store.isTrashAvailable) {
                store.send(.deleteSelectionButtonTapped)
            }
        }
    }
}

@MainActor
private enum PreviewFixture {
    static let access = FileAccess(
        canRead: true,
        canWrite: true,
        canUpload: true,
        canDelete: true,
        canShare: true,
        canDownload: true
    )

    static func file(_ name: String, kind: String, size: Int64, daysAgo: Double) -> FileItem {
        FileItem(
            name: name,
            path: SampleName.documents,
            dateModified: Date(timeIntervalSinceReferenceDate: 815_000_000 - daysAgo * TimeInterval.day),
            size: size,
            kind: kind
        )
    }

    static func store(
        _ items: [FileItem],
        folderSizes: [FileItem.ID: Int64] = [:],
        access: FileAccess = access
    ) -> StoreOf<BrowseFeature> {
        var state = BrowseFeature.State(
            serverURL: URL(fileURLWithPath: "/"),
            directoryPath: SampleName.documents,
            title: SampleName.documents
        )
        state.items = IdentifiedArray(uniqueElements: items)
        state.selectedItemIDs = Set(items.map(\.id))
        state.access = access
        state.folderSizing.folderSizes = folderSizes
        state.inspector.infoSource = .selection
        state.isTrashAvailable = true
        return Store(initialState: state) { BrowseFeature() }
    }

    static func inspector(
        _ items: [FileItem],
        folderSizes: [FileItem.ID: Int64] = [:],
        access: FileAccess = access
    ) -> some View {
        SelectionInspector(store: store(items, folderSizes: folderSizes, access: access))
            .frame(width: InspectorMetrics.width, height: 880)
            .background(Color.regularCard)
    }
}

#Preview("Files") {
    PreviewFixture.inspector([
        PreviewFixture.file("Contract signed.pdf", kind: "pdf", size: 655_000, daysAgo: 236),
        PreviewFixture.file("Budget 2026.xlsx", kind: "xlsx", size: 90_000, daysAgo: 12),
        PreviewFixture.file("Proposal.docx", kind: "docx", size: 225_000, daysAgo: 0),
    ])
}

#Preview("Folders and files") {
    let invoices = FileItem(
        name: "Invoices",
        path: SampleName.documents,
        dateModified: .distantPast,
        size: 0,
        kind: FileItem.directoryKind
    )
    let photos = FileItem(
        name: SampleName.photos,
        path: SampleName.documents,
        dateModified: .distantPast,
        size: 0,
        kind: FileItem.directoryKind
    )
    return PreviewFixture.inspector(
        [invoices, photos, PreviewFixture.file(SampleName.notesText, kind: "txt", size: 4_000, daysAgo: 3)],
        folderSizes: [invoices.id: 12_400_000]
    )
}

#Preview("Folders only") {
    let invoices = FileItem(
        name: "Invoices",
        path: SampleName.documents,
        dateModified: .distantPast,
        size: 0,
        kind: FileItem.directoryKind
    )
    let photos = FileItem(
        name: SampleName.photos,
        path: SampleName.documents,
        dateModified: .distantPast,
        size: 0,
        kind: FileItem.directoryKind
    )
    return PreviewFixture.inspector([invoices, photos], folderSizes: [invoices.id: 12_400_000, photos.id: 800_000])
}

#Preview("More menu") {
    ActionMenuPanel {
        SelectionMoreMenu(store: PreviewFixture.store([
            PreviewFixture.file(SampleName.notesText, kind: "txt", size: 4_000, daysAgo: 3),
            PreviewFixture.file("draft.txt", kind: "txt", size: 2_000, daysAgo: 1),
        ]))
    }
    .background(Color.regularCard)
}

#Preview("Read only") {
    PreviewFixture.inspector(
        [
            PreviewFixture.file(SampleName.notesText, kind: "txt", size: 4_000, daysAgo: 3),
            PreviewFixture.file("draft.txt", kind: "txt", size: 2_000, daysAgo: 1),
        ],
        access: FileAccess(
            canRead: true,
            canWrite: false,
            canUpload: false,
            canDelete: false,
            canShare: false,
            canDownload: false
        )
    )
}

#Preview("Many items") {
    PreviewFixture.inspector((1 ... 64).map {
        PreviewFixture.file("IMG_\($0).jpg", kind: "jpg", size: 2_400_000, daysAgo: Double($0))
    })
}
