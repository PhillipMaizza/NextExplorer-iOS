import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

public struct PickerItemTile: Sendable {
    let make: @MainActor @Sendable (FileItem, CGFloat) -> AnyView

    public init(_ make: @escaping @MainActor @Sendable (FileItem, CGFloat) -> AnyView) {
        self.make = make
    }
}

public extension EnvironmentValues {
    @Entry var pickerItemTile: PickerItemTile?
}

public enum PickerMetrics {
    #if os(macOS)
        static let width: CGFloat = 900
        public static let bodyHeight: CGFloat? = 480
        public static let sheetWidth: CGFloat? = width
        static let sidebarWidth: CGFloat = 190
        static let searchWidth: CGFloat = 200
        static let barHeight: CGFloat = .size40
        public static let rowHeight: CGFloat = .size40
    #else
        static let width: CGFloat = 1080
        public static let bodyHeight: CGFloat? = nil
        public static let sheetWidth: CGFloat? = nil
        static let portraitHeight: CGFloat = 1100
        static let landscapeHeight: CGFloat = 960
        static let landscapeWidth: CGFloat = 1240
        static let minimumHeight: CGFloat = 360
        static let screenMargin: CGFloat = .space40
        static let sidebarWidth: CGFloat = 240
        static let searchWidth: CGFloat = 260
        static let barHeight: CGFloat = .size48
        public static let rowHeight: CGFloat = .size40
    #endif
    public static let tileSize: CGFloat = 28
    static let stackTile: CGFloat = .size32
    static let stackStep: CGFloat = .size16
    static let stackHeight: CGFloat = .size44
    static let stackTilt: Double = 8
    static let stackRing: CGFloat = .size2
}

private typealias Metrics = PickerMetrics

public struct PickerItemStack: View {
    let items: [FileItem]
    @Environment(\.pickerItemTile) private var tile

    private var shown: [FileItem] {
        Array(items.prefix(3))
    }

    public init(items: [FileItem]) {
        self.items = items
    }

    public var body: some View {
        ZStack(alignment: .leading) {
            ForEach(Array(shown.enumerated()), id: \.element.id) { index, item in
                let shape = RoundedRectangle(cornerRadius: Metrics.stackTile * .tileCornerRatio, style: .continuous)
                tileView(item)
                    .frame(width: Metrics.stackTile, height: Metrics.stackTile)
                    .background(Color.regularCard, in: shape)
                    .clipShape(shape)
                    .overlay(shape.strokeBorder(Color.regularCard, lineWidth: Metrics.stackRing))
                    .rotationEffect(.degrees(tilt(index)))
                    .offset(x: CGFloat(index) * Metrics.stackStep)
            }
        }
        .frame(
            width: Metrics.stackTile + CGFloat(max(shown.count - 1, 0)) * Metrics.stackStep,
            height: Metrics.stackHeight,
            alignment: .leading
        )
        .environment(\.backgroundProminence, .increased)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func tileView(_ item: FileItem) -> some View {
        if let tile {
            tile.make(item, Metrics.stackTile)
        } else {
            FolderTile(
                size: Metrics.stackTile,
                glyph: item.isDirectory ? IconKit.folderFill : IconKit.document,
                tint: item.isDirectory ? .accent : .secondaryDS
            )
        }
    }

    private func tilt(_ index: Int) -> Double {
        guard shown.count > 1 else { return .zero }
        return -Metrics.stackTilt + 2 * Metrics.stackTilt * Double(index) / Double(shown.count - 1)
    }
}

public struct PickerSidebar: View {
    let recents: [String]
    let locations: [FileItem]
    let activeLocation: String?
    let directoryPath: String
    let onRecent: (String) -> Void
    let onLocation: (String) -> Void
    let rowHeight: CGFloat
    let tileSize: CGFloat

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
        self.rowHeight = rowHeight
        self.tileSize = tileSize
        self.recents = recents
        self.locations = locations
        self.activeLocation = activeLocation
        self.directoryPath = directoryPath
        self.onRecent = onRecent
        self.onLocation = onLocation
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: .space2) {
                if !recents.isEmpty {
                    heading(L10n.Browse.destinationPickerRecent)
                    ForEach(recents, id: \.self) { path in
                        row(
                            PersonalSpace.folderTitle(path),
                            glyph: path == PersonalSpace.rootPath ? IconKit.person : IconKit.folderFill,
                            isActive: path == directoryPath
                        ) { onRecent(path) }
                    }
                }
                if !locations.isEmpty {
                    heading(L10n.Browse.destinationPickerLocations)
                        .padding(.top, recents.isEmpty ? .zero : .space8)
                    ForEach(locations) { location in
                        row(
                            PersonalSpace.displayName(forSegment: location.name, isFirstSegment: true),
                            glyph: location.id == PersonalSpace.rootPath ? IconKit.person : IconKit.folderFill,
                            isActive: location.id == activeLocation
                        ) { onLocation(location.id) }
                    }
                }
            }
            .padding(.space8)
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

    private func row(_ title: String, glyph: Image, isActive: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            PickerRow(
                name: title,
                detail: nil,
                isDirectory: true,
                showsChevron: false,
                isSelected: isActive,
                glyph: glyph,
                tileSize: tileSize
            )
            .padding(.horizontal, .space8)
            .frame(height: rowHeight)
            .background(
                RoundedRectangle(cornerRadius: .radiusSmall, style: .continuous)
                    .fill(isActive ? Color.regularSelection : .clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }
}

public struct PickerPathBar: View {
    let crumbs: [PathCrumb]
    let isRefining: Bool
    let onCrumb: (String) -> Void

    public init(
        crumbs: [PathCrumb],
        isRefining: Bool,
        onCrumb: @escaping (String) -> Void
    ) {
        self.crumbs = crumbs
        self.isRefining = isRefining
        self.onCrumb = onCrumb
    }

    public var body: some View {
        HStack(spacing: .space8) {
            Button { onCrumb("") } label: {
                IconKit.home
                    .foregroundStyle(crumbs.isEmpty ? Color.regularChromeText : Color.regularChromeSecondary)
            }
            .buttonStyle(.plain)
            .disabled(crumbs.isEmpty)
            .accessibilityLabelWithTooltip(L10n.Browse.navigationTitle)
            ForEach(Array(crumbs.enumerated()), id: \.element.path) { index, crumb in
                IconKit.chevronRight
                    .imageScale(.small)
                    .fontWeight(.black)
                    .foregroundStyle(Color.regularChromeSecondary)
                    .accessibilityHidden(true)
                if index == crumbs.count - 1 {
                    Text(crumb.title)
                        .type(.body3(.semibold))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .layoutPriority(1)
                } else {
                    Button(crumb.title) { onCrumb(crumb.path) }
                        .buttonStyle(.plain)
                        .type(.body3(.semibold), style: .secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            Spacer(minLength: .zero)
            if isRefining {
                DSSpinner(size: .small)
                    .regularDialogReveal()
            }
        }
        .foregroundStyle(Color.regularChromeText)
        .padding(.horizontal, .space8)
        .frame(height: Metrics.barHeight)
    }
}

struct PickerNewFolderDialog: View {
    let store: StoreOf<DestinationPickerFeature>
    @FocusState private var isFocused: Bool

    private var draft: DestinationPickerFeature.NewFolderDraft {
        store.newFolder ?? .init()
    }

    var body: some View {
        FormSheet(
            title: L10n.Browse.newFolderTitle,
            confirmTitle: L10n.Browse.newFolderConfirm,
            isConfirmEnabled: draft.canCreate,
            phase: FormSheetPhase(isWorking: draft.phase == .loading),
            errorMessage: draft.phase.errorMessage,
            onCancel: { store.send(.newFolderCancelled) },
            onConfirm: { store.send(.newFolderConfirmed) }
        ) {
            FormSheetRow(L10n.Browse.renameNamePlaceholder) {
                DSTextField(
                    L10n.Browse.newFolderPlaceholder,
                    text: Binding(get: { draft.name }, set: { store.send(.newFolderNameChanged($0)) }),
                    prompt: L10n.Browse.newFolderPlaceholder,
                    isInvalid: draft.problem != nil
                )
                .focused($isFocused)
                .autocorrectionDisabled()
                .onSubmit { store.send(.newFolderConfirmed) }
                if let problem = draft.problem {
                    DSNote(problem, kind: .error)
                        .regularDialogReveal()
                }
            }
        }
        .task { isFocused = true }
    }
}

public struct PickerRow: View {
    let name: String
    let detail: String?
    let isDirectory: Bool
    let showsChevron: Bool
    var isSelected = false
    var glyph = IconKit.folderFill
    var tileSize = Metrics.tileSize
    var icon: AnyView?

    public init(
        name: String,
        detail: String?,
        isDirectory: Bool,
        showsChevron: Bool,
        isSelected: Bool = false,
        glyph: Image = IconKit.folderFill,
        tileSize: CGFloat = PickerMetrics.tileSize,
        icon: AnyView? = nil
    ) {
        self.name = name
        self.detail = detail
        self.isDirectory = isDirectory
        self.showsChevron = showsChevron
        self.isSelected = isSelected
        self.glyph = glyph
        self.tileSize = tileSize
        self.icon = icon
    }

    public var body: some View {
        HStack(spacing: .space8) {
            if let icon {
                icon
            } else if isDirectory {
                FolderTile(size: tileSize, glyph: glyph)
                    .environment(\.backgroundProminence, isSelected ? .increased : .standard)
            } else {
                IconKit.document
                    .iconFrame(tileSize)
                    .foregroundStyle(Color.regularChromeSecondary)
                    .accessibilityHidden(true)
            }
            Text(name)
                .type(.body2(.regular))
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: .space8)
            if let detail {
                Text(detail)
                    .type(.body3(.regular), style: .secondary)
                    .lineLimit(1)
                    .truncationMode(.head)
            }
            if showsChevron {
                IconKit.chevronRight
                    .imageScale(.small)
                    .foregroundStyle(Color.regularChromeSecondary)
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(Color.regularChromeText)
        .frame(minHeight: Metrics.rowHeight)
        .accessibilityElement(children: .combine)
    }
}

#Preview("Item stack and path bar") {
    VStack(alignment: .leading, spacing: .space16) {
        PickerItemStack(items: [
            FileItem(
                name: "Q3 Report.pdf",
                path: SampleName.projects,
                dateModified: .distantPast,
                size: 0,
                kind: "pdf"
            ),
            FileItem(
                name: "Budget.xlsx",
                path: SampleName.projects,
                dateModified: .distantPast,
                size: 0,
                kind: "xlsx"
            ),
            FileItem(
                name: SampleName.photos,
                path: SampleName.projects,
                dateModified: .distantPast,
                size: 0,
                kind: FileItem.directoryKind
            ),
        ])
        PickerPathBar(
            crumbs: PathCrumb.trail(for: "personal/Projects"),
            isRefining: false,
            onCrumb: { _ in }
        )
    }
    .padding()
    .frame(width: 420)
    .background(Color.regularCard)
}
