import DesignSystem
import SwiftUI

private enum Metrics {
    static let circleSize: CGFloat = .size40
    static let nameWidth: CGFloat = .size56
}

public struct SharePersonTile<Avatar: View>: View {
    private let caption: String
    private let isCaptionBold: Bool
    private let avatar: Avatar

    public init(caption: String, isCaptionBold: Bool = false, @ViewBuilder avatar: () -> Avatar) {
        self.caption = caption
        self.isCaptionBold = isCaptionBold
        self.avatar = avatar()
    }

    public var body: some View {
        VStack(spacing: .space4) {
            avatar.frame(width: Metrics.circleSize, height: Metrics.circleSize)
            Text(caption)
                .type(.caption(isCaptionBold ? .bold : .regular), style: .secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .frame(width: Metrics.nameWidth)
    }
}

public extension SharePersonTile where Avatar == AvatarView {
    init(name: String) {
        let firstNameAboveSurname = name.split(separator: " ", maxSplits: 1).joined(separator: "\n")
        self.init(caption: firstNameAboveSurname) { AvatarView.person(name, size: Metrics.circleSize) }
    }
}

#Preview {
    HStack(alignment: .top, spacing: .space12) {
        SharePersonTile(name: "Jamie Rivera")
        SharePersonTile(name: "Sam Okafor")
    }
    .padding(.space16)
}
