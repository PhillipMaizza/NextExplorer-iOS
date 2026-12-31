import DesignSystem
import Localization
import SwiftUI

public struct SupporterMark: View {
    public init() {}

    public var body: some View {
        DSChip(text: L10n.TipJar.supporter, tone: .amber, size: .small)
    }
}

#Preview {
    SupporterMark()
}
