import SwiftUI

public extension View {
    func regularTextSelection() -> some View {
        #if os(macOS)
            textSelection(.enabled)
        #else
            self
        #endif
    }
}
