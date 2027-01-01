import CoreModels
import DesignSystem
import Localization
import SwiftUI

public extension FileItem {
    var kindTitle: String {
        Self.kindTitle(for: kind, isDirectory: isDirectory)
    }

    static func kindTitle(for kind: String, isDirectory: Bool) -> String {
        if isDirectory {
            L10n.FileInfo.navigationTitleFolder
        } else if kind.isEmpty || kind == unknownKind {
            L10n.UnsupportedPreview.genericType
        } else {
            kind.uppercased()
        }
    }

    var typeIcon: Image {
        isDirectory ? IconKit.folderFill : IconKit.document
    }
}
