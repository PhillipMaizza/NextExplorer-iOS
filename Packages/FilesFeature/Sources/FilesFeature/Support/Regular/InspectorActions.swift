import CoreModels
import DesignSystem
import Localization
import SwiftUI

public struct InspectorAction {
    let perform: () -> Void

    public func callAsFunction() {
        perform()
    }
}

public extension FocusedValues {
    @Entry var closeInspector: InspectorAction?
    @Entry var openInspector: InspectorAction?
}

struct InspectorToggle {
    let isShown: Bool
    let isOpen: Bool
    let onToggle: () -> Void
}
