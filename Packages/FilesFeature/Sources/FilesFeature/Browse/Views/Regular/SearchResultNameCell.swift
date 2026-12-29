import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

struct SearchResultNameCell: View {
    let result: SearchResultItem
    let isFavorite: Bool
    var serverURL: URL?

    var body: some View {
        HStack(spacing: .space8) {
            icon
            VStack(alignment: .leading, spacing: .space2) {
                FileNameText(name: result.name, isDirectory: result.isDirectory)
                if let match = searchResultMatchDescription(result) {
                    Text(match)
                        .type(.body3(.regular))
                        .foregroundStyle(.tableDetail)
                        .lineLimit(1)
                }
            }
            if isFavorite {
                TableBadge(image: IconKit.starFill, label: L10n.Favorites.accessibilityBadge)
            }
        }
    }

    @ViewBuilder
    private var icon: some View {
        if let file = result.thumbnailFile {
            FileTile(item: file, serverURL: serverURL)
        } else {
            ItemTile(name: result.name, isDirectory: result.isDirectory)
        }
    }
}

#Preview("Name cells") {
    VStack(alignment: .leading, spacing: .space12) {
        SearchResultNameCell(
            result: SearchResultItem(
                name: SampleName.quarterlyReport,
                path: SampleName.documents,
                kind: SearchResultItem.fileKind,
                matchLine: "report",
                matchLineNumber: 1,
                isNameMatch: true,
                isContentMatch: true
            ),
            isFavorite: false
        )
        SearchResultNameCell(
            result: SearchResultItem(
                name: "Reports",
                path: "",
                kind: SearchResultItem.directoryKind,
                isNameMatch: true
            ),
            isFavorite: true
        )
    }
    .padding()
    .background(Color.regularCard)
}
