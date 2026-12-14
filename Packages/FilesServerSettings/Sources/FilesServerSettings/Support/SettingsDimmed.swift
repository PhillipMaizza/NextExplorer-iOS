import DesignSystem
import SwiftUI

public extension View {
    func settingsDimmed(_ isDimmed: Bool) -> some View {
        opacity(isDimmed ? Double.opacityHalf : 1)
    }
}
