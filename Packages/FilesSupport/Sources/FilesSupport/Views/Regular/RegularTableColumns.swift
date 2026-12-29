#if os(iOS)
    import SwiftUI

    public enum RegularTableWidth: Equatable, Sendable {
        case fixed(CGFloat)
        case flexible(min: CGFloat)
        case growing(min: CGFloat, max: CGFloat)

        var minimum: CGFloat {
            switch self {
            case let .fixed(width), let .flexible(min: width), let .growing(min: width, max: _): width
            }
        }
    }

    public struct RegularTableSection<Item: Identifiable>: Identifiable {
        public init(id: String, items: [Item], header: AnyView) {
            self.id = id
            self.items = items
            self.header = header
        }

        public let id: String
        let items: [Item]
        let header: AnyView
    }

    public struct RegularTableColumn<ID: Hashable>: Identifiable {
        public init(id: ID, title: String, width: RegularTableWidth, isSortable: Bool = false) {
            self.id = id
            self.title = title
            self.width = width
            self.isSortable = isSortable
        }

        public let id: ID
        let title: String
        let width: RegularTableWidth
        var isSortable = false
    }

    struct TableColumnsLayout: Layout {
        let widths: [RegularTableWidth]
        let spacing: CGFloat

        func resolvedWidths(in total: CGFloat) -> [CGFloat] {
            let gaps = spacing * CGFloat(max(widths.count - 1, 0))
            let minimums = widths.reduce(CGFloat.zero) { $0 + $1.minimum }
            let extra = max(.zero, total - gaps - minimums)
            let stretching = widths.reduce(CGFloat.zero) { sum, width in
                if case .fixed = width { sum } else { sum + width.minimum }
            }
            let grown = widths.map { width in
                guard case let .growing(minimum, maximum) = width else { return width.minimum }
                return min(maximum, minimum + extra * minimum / stretching)
            }
            let left = extra - (grown.reduce(.zero, +) - minimums)
            let flexible = widths.reduce(CGFloat.zero) { sum, width in
                if case let .flexible(minimum) = width { sum + minimum } else { sum }
            }
            return zip(widths, grown).map { width, value in
                guard case let .flexible(minimum) = width else { return value }
                return minimum + left * minimum / flexible
            }
        }

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
            let total = proposal.width ?? widths.reduce(CGFloat.zero) { $0 + $1.minimum }
            let resolved = resolvedWidths(in: total)
            let height = zip(subviews, resolved).reduce(CGFloat.zero) { tallest, pair in
                max(tallest, pair.0.sizeThatFits(ProposedViewSize(width: pair.1, height: proposal.height)).height)
            }
            return CGSize(width: total, height: height)
        }

        func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
            var x = bounds.minX
            for (subview, width) in zip(subviews, resolvedWidths(in: bounds.width)) {
                subview.place(
                    at: CGPoint(x: x, y: bounds.midY),
                    anchor: .leading,
                    proposal: ProposedViewSize(width: width, height: bounds.height)
                )
                x += width + spacing
            }
        }
    }
#endif
