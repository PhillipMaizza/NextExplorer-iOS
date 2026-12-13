import CoreModels
import DesignSystem
import SwiftUI

public struct ItemIcon: View {
    let kind: String
    let isDirectory: Bool

    public init(kind: String, isDirectory: Bool) {
        self.kind = kind
        self.isDirectory = isDirectory
    }

    public init(name: String, isDirectory: Bool) {
        self.init(kind: name.fileKind, isDirectory: isDirectory)
    }

    public var body: some View {
        Group {
            if isDirectory {
                TableFolderIcon(image: IconKit.folderFill, tint: Color.accent)
            } else {
                FileTypeIcon(kind: kind)
                    .frame(width: BrowseTableMetrics.iconSize, height: BrowseTableMetrics.iconSize)
            }
        }
        .accessibilityHidden(true)
    }
}

public struct ItemTile: View {
    public init(kind: String, isDirectory: Bool, size: CGFloat, folderGlyph: Image = IconKit.folderFill) {
        self.kind = kind

        self.isDirectory = isDirectory

        self.size = size
        self.folderGlyph = folderGlyph
    }

    let kind: String
    let isDirectory: Bool
    public let size: CGFloat
    var folderGlyph = IconKit.folderFill
    @Environment(\.backgroundProminence) private var prominence

    public var body: some View {
        Group {
            if isDirectory {
                FolderTile(size: size, glyph: folderGlyph)
            } else {
                FileTypeIcon(kind: kind)
                    .background(
                        prominence == .increased ? Color.regularCard : .clear,
                        in: RoundedRectangle(
                            cornerRadius: size * FileTypeIcon.cornerFraction,
                            style: .continuous
                        )
                    )
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

public extension ItemTile {
    init(name: String, isDirectory: Bool, size: CGFloat = BrowseTableMetrics.tileSize) {
        self.init(kind: name.fileKind, isDirectory: isDirectory, size: size)
    }
}

#Preview("Tiles") {
    HStack(spacing: .space16) {
        ItemTile(kind: FileItem.directoryKind, isDirectory: true, size: .size40)
        ItemTile(kind: "md", isDirectory: false, size: .size40)
        ItemTile(kind: FileItem.directoryKind, isDirectory: true, size: .size64)
    }
    .padding()
    .background(Color.regularCard)
}

#Preview("Folder and file") {
    HStack(spacing: .space16) {
        ItemIcon(name: "Media", isDirectory: true)
        ItemIcon(name: "Welcome.pdf", isDirectory: false)
        ItemIcon(name: SampleName.vacationJPG, isDirectory: false)
    }
    .padding()
    .background(Color.regularCard)
}
