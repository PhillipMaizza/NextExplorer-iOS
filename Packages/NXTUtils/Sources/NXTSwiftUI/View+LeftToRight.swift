import SwiftUI

public extension View {
    func leftToRightText() -> some View {
        environment(\.layoutDirection, .leftToRight)
    }
}
