import DesignSystem
import SwiftUI

enum SharePeopleStripMetrics {
    static let minimumStep: CGFloat = .size56 + .space12
    static let inset: CGFloat = .space16
    private static let peek: CGFloat = 0.5

    static func step(in width: CGFloat) -> CGFloat {
        let room = max(width - inset, minimumStep)
        let whole = max((room / minimumStep - peek).rounded(.down), 1)
        return room / (whole + peek)
    }
}

public struct SharePeopleStrip<Tiles: View>: View {
    private let tiles: Tiles

    public init(@ViewBuilder tiles: () -> Tiles) {
        self.tiles = tiles()
    }

    public var body: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: .zero) {
                ForEach(subviews: tiles) { tile in
                    tile.containerRelativeFrame(.horizontal, alignment: .topLeading) { width, _ in
                        SharePeopleStripMetrics.step(in: width)
                    }
                }
            }
            .padding(.leading, SharePeopleStripMetrics.inset)
            .padding(.vertical, SharePeopleStripMetrics.inset)
        }
        .scrollIndicators(.hidden)
    }
}

#Preview {
    SharePeopleStrip {
        ForEach(["Anna Moreau", "Jonas Keller", "Lea Sato", "Jamie Rivera", "Sam Okafor"], id: \.self) {
            SharePersonTile(name: $0)
        }
    }
    .background(Color.backgroundSecondary, in: RoundedRectangle(cornerRadius: .radiusCard))
    .padding(.space16)
}
