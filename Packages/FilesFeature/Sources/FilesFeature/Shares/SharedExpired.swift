import DesignSystem
import SwiftUI

extension View {
    func dimmedWhenExpired(_ isExpired: Bool) -> some View {
        opacity(isExpired ? .opacityHalf : 1)
    }
}
