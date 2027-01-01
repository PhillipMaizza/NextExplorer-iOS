import DesignSystem
import FilesShareLinks
import SwiftUI

extension View {
    func dimmedWhenExpired(_ isExpired: Bool) -> some View {
        opacity(isExpired ? .opacityHalf : 1)
    }
}
