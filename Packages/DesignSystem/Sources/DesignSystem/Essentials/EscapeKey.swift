import SwiftUI

public extension View {
    func onEscape(perform action: @escaping () -> Void) -> some View {
        #if os(macOS)
            onExitCommand(perform: action)
        #else
            onKeyPress(.escape) {
                action()
                return .handled
            }
        #endif
    }
}
