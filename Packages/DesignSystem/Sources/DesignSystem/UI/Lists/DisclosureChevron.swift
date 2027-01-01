import SwiftUI

public struct DisclosureChevron: View {
    private let isExpanded: Bool
    @Environment(\.layoutDirection) private var layoutDirection

    private static let turn: Double = 90

    public init(isExpanded: Bool) {
        self.isExpanded = isExpanded
    }

    private var expandedAngle: Angle {
        .degrees(layoutDirection == .rightToLeft ? -Self.turn : Self.turn)
    }

    public var body: some View {
        DSChevron()
            .rotationEffect(isExpanded ? expandedAngle : .zero)
            .animation(DSMotion.listDiff, value: isExpanded)
    }
}

#Preview {
    HStack {
        DisclosureChevron(isExpanded: false)
        DisclosureChevron(isExpanded: true)
    }
    .padding()
}
