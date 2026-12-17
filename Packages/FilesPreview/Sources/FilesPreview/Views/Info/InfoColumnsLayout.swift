import SwiftUI

struct InfoColumnsLayout: Layout {
    let firstShare: CGFloat
    let spacing: CGFloat

    private func widths(in total: CGFloat) -> (first: CGFloat, second: CGFloat) {
        let free = max(0, total - spacing * 2)
        return (free * firstShare, free * (1 - firstShare))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        precondition(subviews.count == 3, "InfoColumnsLayout takes a value, a divider and a value")
        let total = proposal.replacingUnspecifiedDimensions().width
        let (first, second) = widths(in: total)
        let height = max(
            subviews[0].sizeThatFits(.init(width: first, height: nil)).height,
            subviews[2].sizeThatFits(.init(width: second, height: nil)).height
        )
        return CGSize(width: total, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        let (first, second) = widths(in: bounds.width)
        subviews[0].place(at: bounds.origin, proposal: .init(width: first, height: bounds.height))
        subviews[1].place(
            at: CGPoint(x: bounds.minX + first + spacing, y: bounds.minY),
            proposal: .init(width: nil, height: bounds.height)
        )
        subviews[2].place(
            at: CGPoint(x: bounds.minX + first + spacing * 2, y: bounds.minY),
            proposal: .init(width: second, height: bounds.height)
        )
    }
}

#Preview("Info columns") {
    InfoColumnsLayout(firstShare: 0.5, spacing: .space12) {
        Text(verbatim: "Kind")
        Divider()
        Text(verbatim: "Size")
    }
    .padding(.space24)
}
