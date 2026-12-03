@testable import DesignSystem
import SwiftUI
import Testing

struct FieldSizeTests {
    @Test(arguments: [
        (FieldSize.regular, CGFloat.zero),
        (.compact, .zero),
        (.flexible, .space4),
        (.touch, .zero),
    ])
    func onlyFlexibleFieldsPadVertically(size: FieldSize, padding: CGFloat) {
        #expect(size.verticalPadding == padding)
    }
}
