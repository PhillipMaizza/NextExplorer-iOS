import AppStorageKeys
import CoreModels
import DesignSystem
import Localization
import SampleData
import SwiftUI

private enum Constants {
    static let badgeSize: CGFloat = .size16
    static let badgeGlyph: CGFloat = 9
    static let badgeRing: CGFloat = 3
    static let badgeOffset: CGFloat = .space4
}

public struct BrowseNameCell: View {
    public init(
        item: FileItem,
        title: String,
        glyph: Image = IconKit.folderFill,
        serverURL: URL? = nil,
        isRenaming: Bool = false,
        isCut: Bool = false,
        isLaunchFolder: Bool = false,
        isOffline: Bool = false,
        isFavorite: Bool = false,
        matchedSource: PreviewMatchedSource? = nil,
        onRenameCommit: @escaping (String) -> Void = { _ in },
        onRenameCancel: @escaping () -> Void = {}
    ) {
        self.item = item

        self.title = title

        self.glyph = glyph

        self.serverURL = serverURL

        self.isRenaming = isRenaming

        self.isCut = isCut

        self.isLaunchFolder = isLaunchFolder

        self.isOffline = isOffline

        self.isFavorite = isFavorite

        self.matchedSource = matchedSource
        self.onRenameCommit = onRenameCommit
        self.onRenameCancel = onRenameCancel
    }

    let item: FileItem
    let title: String
    var glyph = IconKit.folderFill
    var serverURL: URL?
    var isRenaming = false
    var isCut = false
    var isLaunchFolder = false
    var isOffline = false
    var isFavorite = false
    var matchedSource: PreviewMatchedSource?
    var onRenameCommit: (String) -> Void = { _ in }
    var onRenameCancel: () -> Void = {}

    @AppStorage(AppStorageKeys.showFilenameExtensions) private var shouldShowFilenameExtensions = true
    @AppStorage(AppStorageKeys.showExtensionWhenRenaming) private var shouldShowExtensionWhenRenaming = false

    public var body: some View {
        HStack(spacing: .space8) {
            FileTile(item: item, serverURL: serverURL, glyph: glyph)
                .previewMatchedSource(matchedSource)
                .overlay(alignment: .bottomTrailing) {
                    if isLaunchFolder {
                        launchBadge
                    }
                }
            #if os(macOS)
                if isRenaming {
                    InlineRenameField(
                        originalName: item.name,
                        isDirectory: item.isDirectory,
                        showsExtension: shouldShowExtensionWhenRenaming,
                        onCommit: onRenameCommit,
                        onCancel: onRenameCancel
                    )
                } else {
                    name
                }
            #else
                name
            #endif
            if isOffline {
                TableBadge(image: IconKit.downloadFill, label: L10n.Offline.badgeAvailable, tint: .tertiaryText)
            }
            if isFavorite {
                TableBadge(image: IconKit.starFill, label: L10n.Favorites.accessibilityBadge)
            }
        }
    }

    private var launchBadge: some View {
        Circle()
            .fill(Color.accent)
            .frame(width: Constants.badgeSize, height: Constants.badgeSize)
            .overlay {
                IconKit.homeFill
                    .iconFrame(Constants.badgeGlyph)
                    .foregroundStyle(Color.regularCard)
            }
            .background(Circle().fill(Color.regularCard).padding(-Constants.badgeRing))
            .offset(x: Constants.badgeOffset, y: Constants.badgeOffset)
            .accessibilityElement()
            .accessibilityLabel(L10n.Settings.rowOpensAtLaunch)
    }

    private var name: some View {
        FileNameText(name: title, isDirectory: item.isDirectory)
            .accessibilityValue(isCut ? L10n.Browse.actionCut : "")
    }
}

private enum PreviewFixture {
    static let folder = FileItem(
        name: SampleName.projects,
        path: "",
        dateModified: .distantPast,
        size: 0,
        kind: FileItem.directoryKind
    )
    static let serverURL = SampleServer.cloudURL
    static let photo = FileItem(
        name: SampleName.beachJPG,
        path: "",
        dateModified: .distantPast,
        size: 2_400_000,
        kind: "jpg"
    )
    static let file = FileItem(
        name: SampleName.reportPDF,
        path: "",
        dateModified: .distantPast,
        size: 182_000,
        kind: "pdf"
    )
}

#Preview("Name cells") {
    VStack(alignment: .leading, spacing: .space12) {
        BrowseNameCell(item: PreviewFixture.folder, title: PreviewFixture.folder.name, isFavorite: true)
        BrowseNameCell(
            item: PreviewFixture.folder,
            title: PreviewFixture.folder.name,
            isLaunchFolder: true,
            isOffline: true
        )
        BrowseNameCell(item: PreviewFixture.file, title: PreviewFixture.file.name, isOffline: true)
        BrowseNameCell(item: PreviewFixture.folder, title: L10n.Browse.myFiles, glyph: IconKit.person)
        BrowseNameCell(item: PreviewFixture.file, title: PreviewFixture.file.name, isRenaming: true)
        BrowseNameCell(
            item: PreviewFixture.photo,
            title: PreviewFixture.photo.name,
            serverURL: PreviewFixture.serverURL
        )
    }
    .padding()
    .previewCanvasWidth(.dialog)
    .background(Color.regularCard)
}
