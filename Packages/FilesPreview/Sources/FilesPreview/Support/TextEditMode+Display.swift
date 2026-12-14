import DesignSystem
import Localization
import SwiftUI

enum TextEditMode: CaseIterable {
    case reading
    case editing

    var toggled: TextEditMode {
        self == .editing ? .reading : .editing
    }

    var actionTitle: String {
        self == .editing ? L10n.Common.save : L10n.Common.edit
    }

    var actionIcon: Image {
        self == .editing ? IconKit.checkmark : IconKit.rename
    }

    var shortcut: KeyboardShortcut? {
        self == .editing ? KeyboardShortcut("s") : nil
    }
}
