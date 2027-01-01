import CoreModels
import DesignSystem
import Foundation
import Localization

public enum FolderContentSummary {
    public static let minimumCrumbs = 2

    public static func text(folders: Int, files: Int) -> String? {
        switch (folders, files) {
        case (0, 0): nil
        case (_, 0): L10n.Browse.folderCount(folders)
        case (0, _): L10n.Browse.fileCount(files)
        default: L10n.Browse.contentSummary(L10n.Browse.folderCount(folders), L10n.Browse.fileCount(files))
        }
    }

    public static func text(for items: some Collection<FileItem>) -> String? {
        let folders = items.count(where: \.isDirectory)
        return text(folders: folders, files: items.count - folders)
    }
}
