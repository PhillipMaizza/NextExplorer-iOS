import DesignSystem
import Localization
import SwiftUI

public enum SaveActionStyle {
    public static var title: String {
        L10n.Browse.actionDownload
    }

    static var icon: Image {
        IconKit.download
    }

    public static func isAvailable(for isDirectory: Bool) -> Bool {
        #if os(macOS)
            true
        #else
            !isDirectory
        #endif
    }
}

public enum MoveActionStyle {
    public static var title: String {
        #if os(macOS)
            L10n.Browse.actionMoveTo
        #elseif os(iOS)
            L10n.Browse.actionMoveToFolder
        #endif
    }
}
