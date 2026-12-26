import SwiftUI

public struct DSChevron: View {
    public init() {}

    public var body: some View {
        IconKit.chevronRight
            .iconFrame(.size12)
            .foregroundStyle(Color.secondaryDS)
            .accessibilityHidden(true)
    }
}

#Preview {
    DSChevron()
        .padding(.space24)
}
