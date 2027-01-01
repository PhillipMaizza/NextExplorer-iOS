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

public struct InspectorToggle {
    public init(isShown: Bool, isOpen: Bool, onToggle: @escaping () -> Void) {
        self.isShown = isShown

        self.isOpen = isOpen

        self.onToggle = onToggle
    }

    public let isShown: Bool
    let isOpen: Bool
    let onToggle: () -> Void
}
