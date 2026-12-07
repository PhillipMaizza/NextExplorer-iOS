import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct BrowseNameCell: View {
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

    var body: some View {
        HStack(spacing: .space8) {
            FileTile(item: item, serverURL: serverURL, glyph: glyph)
                .previewMatchedSource(matchedSource)
            #if os(macOS)
                if isRenaming {
                    InlineRenameField(
                        originalName: item.name,
                        isDirectory: item.isDirectory,
                        onCommit: onRenameCommit,
                        onCancel: onRenameCancel
                    )
                } else {
                    name
                }
            #else
                name
            #endif
            if isLaunchFolder {
                TableBadge(image: IconKit.homeFill, label: L10n.Settings.rowOpensAtLaunch)
            }
            if isOffline {
                TableBadge(image: IconKit.availableOffline, label: L10n.Offline.badgeAvailable)
            }
            if isFavorite {
                TableBadge(image: IconKit.starFill, label: L10n.Favorites.accessibilityBadge)
            }
        }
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
    .background(Color.macCard)
}
