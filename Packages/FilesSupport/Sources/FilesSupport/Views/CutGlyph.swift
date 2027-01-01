import DesignSystem
import Localization
import SwiftUI

public struct CutGlyph: View {
    public init() {}

    public var body: some View {
        IconKit.cut
            .iconFrame(.size16)
            .foregroundStyle(Color.secondaryDS)
            .accessibilityLabel(L10n.Browse.actionCut)
    }
}

#Preview {
    CutGlyph().padding()
}
