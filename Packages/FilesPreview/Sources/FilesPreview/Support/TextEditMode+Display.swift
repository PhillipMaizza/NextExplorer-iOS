import DesignSystem
import Localization
import SwiftUI

enum TextEditMode: CaseIterable {
    case reading
    case editing

    var toggled: TextEditMode {
        switch self {
        case .editing: .reading
        case .reading: .editing
        }
    }

    var actionTitle: String {
        switch self {
        case .editing: L10n.Common.save
        case .reading: L10n.Common.edit
        }
    }

    var actionIcon: Image {
        switch self {
        case .editing: IconKit.checkmark
        case .reading: IconKit.rename
        }
    }

    var shortcut: KeyboardShortcut? {
        switch self {
        case .editing: KeyboardShortcut("s")
        case .reading: nil
        }
    }
}
