import SwiftUI

public struct DSChevron: View {
    private let color: Color

    public init(color: Color = .secondaryDS) {
        self.color = color
    }

    public var body: some View {
        IconKit.chevronRight
            .iconFrame(.iconXSmall)
            .foregroundStyle(color)
            .accessibilityHidden(true)
    }
}

#Preview {
    DSChevron()
        .padding(.space24)
}
