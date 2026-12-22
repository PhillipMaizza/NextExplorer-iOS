import SwiftUI

public struct DSChevron: View {
    public init() {}

    public var body: some View {
        IconKit.chevronRight
            .iconFrame(.iconXSmall)
            .foregroundStyle(Color.secondaryDS)
            .accessibilityHidden(true)
    }
}

#Preview {
    DSChevron()
        .padding(.space24)
}
