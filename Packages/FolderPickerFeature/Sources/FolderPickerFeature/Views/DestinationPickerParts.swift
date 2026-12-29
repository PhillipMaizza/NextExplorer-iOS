import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SampleData
import SwiftUI

extension DestinationPickerFeature.State {
    var refusalMessage: String? {
        switch refusal {
        case .noFolder: L10n.Browse.destinationPickerChooseFolder
        case .noRights: L10n.Browse.destinationPickerNoRights
        case .intoItself: L10n.Browse.destinationPickerIntoItself
        case .alreadyThere: L10n.Browse.destinationPickerAlreadyThere(destinationName)
        case nil: nil
        }
    }

    func headerTitle(fallback: String) -> String {
        purpose.headerTitle(itemCount: headerItemCount, fallback: fallback)
    }

    var showsItemNames: Bool {
        showsItems && purpose != .upload
    }

    var needsRestoreFolder: Bool {
        purpose == .restore && directoryPath.isEmpty
    }

    var showsRestoreGuide: Bool {
        purpose == .restore
    }

    var showsSidebar: Bool {
        !purpose.isPickingFile && purpose != .serverFolder
    }

    var showsNewFolderButton: Bool {
        !purpose.isPickingFile && purpose != .serverFolder
    }

    var noSearchMatchesMessage: String {
        L10n.EmptyState.noSearchMatches(searchQuery)
    }

    var navigationTitle: String {
        purpose.phoneTitle(itemNames: items.map(\.name))
    }

    var openFolderName: String? {
        directoryPath.isEmpty ? nil : (directoryPath as NSString).lastPathComponent
    }

    var phoneRefusalMessage: String? {
        refusal == .noFolder ? nil : refusalMessage
    }

    var showsItems: Bool {
        switch purpose {
        case .move, .copy, .upload, .restore: !items.isEmpty
        case .replaceFile, .launchFolder, .accessRule, .serverFolder: false
        }
    }

    var showsRootNotice: Bool {
        purpose == .upload && directoryPath.isEmpty && !showsSearchResults
    }

    var headerItemCount: Int {
        showsItems ? items.count : 0
    }

    var itemNamesLine: String {
        items.map(\.name).formatted(.list(type: .and))
    }

    var statusMessage: String? {
        if isSearchTermTooShort {
            return SearchHint.tooShort
        }
        if let refusalMessage {
            return refusalMessage
        }
        guard !purpose.isPickingFile, phase == .loaded else { return nil }
        guard !transferDestination.isEmpty else { return L10n.Browse.destinationPickerChooseFolder }
        return L10n.Browse.destinationPickerInto(destinationTrail)
    }

    enum ListDisplay: Equatable {
        case searching
        case searchFailed(String)
        case noSearchResults
        case searchResults
        case loading
        case failed(String)
        case noFolders
        case noFolderMatches
        case folders
    }

    var phoneListDisplay: ListDisplay {
        let display = listDisplay
        switch display {
        case .noFolders, .noFolderMatches, .folders:
            if showsShortcuts {
                return .folders
            }
            if folders.isEmpty {
                return .noFolders
            }
            return displayedFolders.isEmpty ? .noFolderMatches : .folders
        case .searching, .searchFailed, .noSearchResults, .searchResults, .loading, .failed:
            return display
        }
    }

    var showsShortcuts: Bool {
        showsRecentsSection || showsLocationsSection
    }

    var phoneRecentRows: [PickerFolderRow] {
        displayedRecents.map {
            PickerFolderRow(
                id: $0,
                title: ($0 as NSString).lastPathComponent,
                subtitle: PersonalSpace.trail($0),
                glyph: IconKit.time
            )
        }
    }

    var phoneLocationRows: [PickerFolderRow] {
        locations.map {
            PickerFolderRow(
                id: $0.id,
                title: PersonalSpace.displayName(forSegment: $0.name, isFirstSegment: true),
                glyph: $0.id == PersonalSpace.rootPath ? IconKit.person : IconKit.folderFill
            )
        }
    }

    var phoneFoldersTitle: String? {
        guard showsShortcuts else { return nil }
        return openFolderName.map { L10n.Browse.destinationPickerInside($0) } ?? L10n.Browse.destinationPickerLocations
    }

    var phoneFolderRows: [PickerFolderRow] {
        displayedFolders.map {
            PickerFolderRow(
                id: $0.id,
                title: PersonalSpace.displayName(forSegment: $0.name, isFirstSegment: $0.path.isEmpty)
            )
        }
    }

    var phoneSearchRows: [PickerFolderRow] {
        searchResults.map {
            PickerFolderRow(id: $0.id, title: $0.name, subtitle: $0.path.isEmpty ? nil : PersonalSpace.trail($0.path))
        }
    }

    var sidebarRecentRows: [PickerFolderRow] {
        sidebarRecents.map { .sidebarRecent($0, directoryPath: directoryPath) }
    }

    var sidebarLocationRows: [PickerFolderRow] {
        locations.map { .sidebarLocation($0, activeLocation: activeLocation) }
    }

    var searchResultRows: [RegularPickerRow] {
        searchResults.map {
            RegularPickerRow(
                id: $0.id,
                name: $0.name,
                detail: $0.path.isEmpty ? nil : PersonalSpace.trail($0.path),
                isDirectory: $0.isDirectory,
                showsChevron: false
            )
        }
    }

    var folderRows: [RegularPickerRow] {
        displayedFolders.map {
            RegularPickerRow(
                id: $0.id,
                name: PersonalSpace.displayName(forSegment: $0.name, isFirstSegment: $0.path.isEmpty),
                detail: nil,
                isDirectory: $0.isDirectory,
                showsChevron: $0.isDirectory,
                glyph: $0.id == PersonalSpace.rootPath ? IconKit.person : IconKit.folderFill
            )
        }
    }

    var fileRowsBelowFolders: [RegularPickerRow] {
        guard searchQuery.isEmpty else { return [] }
        return files.map { RegularPickerRow(
            id: $0.id,
            name: $0.name,
            detail: nil,
            isDirectory: false,
            showsChevron: false
        ) }
    }

    var listDisplay: ListDisplay {
        if showsSearchResults {
            if searchPhase == .loading, searchResults.isEmpty {
                return .searching
            }
            if let message = searchPhase.errorMessage {
                return .searchFailed(message)
            }
            return searchResults.isEmpty ? .noSearchResults : .searchResults
        }
        if phase == .loading, folders.isEmpty {
            return .loading
        }
        if let message = phase.errorMessage {
            return .failed(message)
        }
        if folders.isEmpty, files.isEmpty {
            return .noFolders
        }
        if displayedFolders.isEmpty, !searchQuery.isEmpty {
            return .noFolderMatches
        }
        return .folders
    }
}

#if os(iOS)
    private enum Metrics {
        static let padding: CGFloat = .space24
        static let contentSpacing: CGFloat = .space24
        static let fieldSpacing: CGFloat = .space8
    }

    struct PickerNewFolderSheet: View {
        @Binding var name: String
        let folder: NewFolderFeature.State
        let onCancel: () -> Void
        let onConfirm: () -> Void
        @FocusState private var isFocused: Bool

        var body: some View {
            DSDynamicHeightSheet {
                VStack(alignment: .leading, spacing: Metrics.contentSpacing) {
                    DSSheetHeader(
                        icon: IconKit.newFolder,
                        title: L10n.Browse.actionNewFolder,
                        closeAccessibilityLabel: L10n.Common.close,
                        onClose: onCancel
                    )
                    VStack(alignment: .leading, spacing: Metrics.fieldSpacing) {
                        DSTextField(
                            L10n.Browse.newFolderPlaceholder,
                            text: $name,
                            prompt: Text(""),
                            focused: $isFocused
                        )
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .onSubmit(onConfirm)
                        if let problem = folder.problem ?? folder.phase.errorMessage {
                            DSNote(problem, kind: .error)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .transition(.opacity)
                        }
                    }
                    .animation(DSMotion.quickFade, value: folder.problem ?? folder.phase.errorMessage)
                    Button(L10n.Browse.newFolderConfirm, action: onConfirm)
                        .buttonStyle(.ds(.primary, width: .full, isLoading: folder.phase == .loading))
                        .disabled(!folder.canCreate)
                }
                .padding(Metrics.padding)
            }
            .task { isFocused = true }
        }
    }

    struct PickerTitle: View {
        let title: String
        let folder: String?

        var body: some View {
            VStack(spacing: .zero) {
                Text(title)
                    .type(.body2(.semibold), style: .primaryOnSurface)
                    .truncationMode(.middle)
                    .accessibilityAddTraits(.isHeader)
                if let folder {
                    Text(folder).type(.caption(.regular), style: .secondary)
                }
            }
            .lineLimit(1)
        }
    }

    struct PickerRefusalLine: View {
        let message: String

        var body: some View {
            DSNote(message, kind: .info)
                .padding(.horizontal, .space16)
                .padding(.vertical, .space8)
        }
    }

    #Preview("New folder") {
        Color.clear.sheet(isPresented: .constant(true)) {
            PickerNewFolderSheet(
                name: .constant("Invoices/2026"),
                folder: NewFolderFeature.State(name: "Invoices/2026"),
                onCancel: {},
                onConfirm: {}
            )
        }
    }

    #Preview("Refusal") {
        PickerRefusalLine(message: L10n.Browse.destinationPickerIntoItself)
    }
#endif

#if DEBUG
    extension DestinationPickerFeature.State {
        static func previewSample() -> Self {
            Self(
                serverURL: SampleServer.exampleURL,
                items: [FileItem(
                    name: SampleName.reportPDF,
                    path: SampleName.documents,
                    dateModified: .now,
                    size: 0,
                    kind: "pdf"
                )]
            )
        }
    }
#endif
