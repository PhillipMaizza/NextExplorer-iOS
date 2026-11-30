import SwiftUI

public extension EnvironmentValues {
    #if os(macOS)
        @Entry var isRegularLayout = true
    #else
        @Entry var isRegularLayout = false
    #endif
    @Entry var layoutSize = CGSize.zero
}
