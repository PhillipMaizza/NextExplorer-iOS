import CoreModels
import DesignSystem
import Localization
import SwiftUI

extension FileItem {
    var kindTitle: String {
        isDirectory ? L10n.FileInfo.navigationTitleFolder : kind.uppercased()
    }

    var typeIcon: Image {
        isDirectory ? IconKit.folderFill : IconKit.document
    }
}

protocol DirectoryFlagged {
    var isDirectory: Bool { get }
}

extension DirectoryFlagged {
    var outlineIcon: Image {
        isDirectory ? IconKit.folder : IconKit.document
    }
}

extension SearchResultItem: DirectoryFlagged {}
extension Share: DirectoryFlagged {}
