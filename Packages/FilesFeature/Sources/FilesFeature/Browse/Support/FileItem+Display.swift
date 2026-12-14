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
