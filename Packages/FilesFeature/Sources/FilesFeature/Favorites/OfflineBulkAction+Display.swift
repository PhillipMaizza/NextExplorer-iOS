import DesignSystem
import SwiftUI

extension OfflineBulkAction {
    var tint: Color? {
        self == .remove ? Color.negative : nil
    }

    var role: ButtonRole? {
        self == .remove ? .destructive : nil
    }
}
