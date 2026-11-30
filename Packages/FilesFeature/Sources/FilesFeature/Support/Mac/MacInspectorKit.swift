import CoreModels
import DesignSystem
import Localization
import SwiftUI

public struct MacInspectorAction {
    let perform: () -> Void

    public func callAsFunction() {
        perform()
    }
}

public extension FocusedValues {
    @Entry var closeMacInspector: MacInspectorAction?
    @Entry var openMacInspector: MacInspectorAction?
}
