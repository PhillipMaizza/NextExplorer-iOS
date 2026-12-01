import SwiftUI

public extension View {
    func macTextSelection() -> some View {
        #if os(macOS)
            textSelection(.enabled)
        #else
            self
        #endif
    }
}
