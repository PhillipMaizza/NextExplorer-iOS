import SwiftUI

public extension View {
    func trailingFade() -> some View {
        mask {
            HStack(spacing: .zero) {
                Color.black
                LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                    .frame(width: .space24)
            }
        }
    }
}
