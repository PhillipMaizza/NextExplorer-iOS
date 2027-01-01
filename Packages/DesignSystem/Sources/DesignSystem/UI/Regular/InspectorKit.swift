import Localization
import SwiftUI

public enum InspectorMetrics {
    public static let width: CGFloat = 340
    public static let separator = "\u{00A0}\u{00B7} "
    public static let gap: CGFloat = .space12
    static let tileTitleMinScale: CGFloat = 0.7
    public static let padding: CGFloat = .space24
    public static let sectionSpacing: CGFloat = .space24
    public static let rowHeight: CGFloat = ControlHeight.xLarge.points
    public static let tileHeight: CGFloat = 62
    public static let pictureScrimOpacity: Double = 0.55
    public static let pictureHeight: CGFloat = 250
    public static let followDelay: Duration = .milliseconds(200)
    public static let reserve = width + gap
}

public struct InspectorReserveKey: PreferenceKey {
    public static let defaultValue: CGFloat = .zero

    public static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

public extension View {
    func inspectorColumn() -> some View {
        frame(width: InspectorMetrics.width)
            .frame(maxHeight: .infinity, alignment: .top)
            .background(
                Color.regularCard,
                in: RoundedRectangle(cornerRadius: .radiusCard, style: .continuous)
            )
            .padding(.leading, PaneInset.section + InspectorMetrics.gap)
            .padding(.trailing, -PaneInset.section)
            .preference(key: InspectorReserveKey.self, value: InspectorMetrics.reserve)
    }
}

public struct InspectorGroup<Content: View>: View {
    private let content: () -> Content

    public init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    public var body: some View {
        Group(subviews: content()) { rows in
            VStack(spacing: .zero) {
                ForEach(rows.indices, id: \.self) { index in
                    rows[index]
                    if index < rows.count - 1 {
                        Rectangle()
                            .fill(Color.regularRaisedLine)
                            .frame(height: .borderWidthHairline)
                    }
                }
            }
        }
        .padding(.horizontal, .space16)
        .padding(.vertical, .space2)
        .regularGroupedRows()
    }
}

public struct InspectorRow: View {
    private let label: String
    private let value: String
    private let icon: Image?
    private let valueLineLimit: Int
    private let valueColor: Color

    public init(
        _ label: String,
        _ value: String,
        icon: Image? = nil,
        valueLineLimit: Int = 1,
        valueColor: Color = Color.primaryDS
    ) {
        self.label = label
        self.value = value
        self.icon = icon
        self.valueLineLimit = valueLineLimit
        self.valueColor = valueColor
    }

    public var body: some View {
        HStack(spacing: .space12) {
            Text(label)
                .type(.body3(.regular), style: .secondary)
                .fixedSize()
            Spacer(minLength: .space8)
            if let icon {
                icon.iconFrame(.size16).foregroundStyle(Color.accent).accessibilityHidden(true)
            }
            Text(value)
                .type(.body3(.regular))
                .foregroundStyle(valueColor)
                .lineLimit(valueLineLimit)
                .multilineTextAlignment(.trailing)
                .truncationMode(.middle)
                .textSelection(.enabled)
        }
        .padding(.vertical, valueLineLimit > 1 ? .space8 : .zero)
        .regularMinHeight(points: InspectorMetrics.rowHeight)
        .accessibilityElement(children: .combine)
    }
}

public struct InspectorSectionHeader: View {
    private let title: String
    private let count: Int?
    private let actionTitle: String?
    private let isDestructive: Bool
    private let action: (() -> Void)?

    public init(
        title: String,
        count: Int? = nil,
        actionTitle: String? = nil,
        isDestructive: Bool = false,
        action: (() -> Void)? = nil
    ) {
        self.title = title
        self.count = count
        self.actionTitle = actionTitle
        self.isDestructive = isDestructive
        self.action = action
    }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: .space8) {
                heading
                Spacer(minLength: .zero)
                actionButton
            }
            VStack(alignment: .leading, spacing: .space4) {
                heading
                actionButton
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var heading: some View {
        HStack(spacing: .space8) {
            Text(title)
                .type(.body2(.bold))
                .accessibilityAddTraits(.isHeader)
            if let count {
                DSChip(text: count.formatted(), tone: .gray, size: .small)
            }
        }
    }

    @ViewBuilder
    private var actionButton: some View {
        if let actionTitle, let action {
            Button(actionTitle, action: action)
                .buttonStyle(.plain)
                .type(.body3(.semibold))
                .foregroundStyle(isDestructive ? Color.negativeText : Color.accentText)
                .dsMinimumHitTarget()
        }
    }
}

public struct InspectorQuickAction {
    let icon: Image
    let title: String
    let isOn: Bool
    let isEnabled: Bool
    let action: () -> Void

    public init(
        icon: Image,
        title: String,
        isOn: Bool = false,
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) {
        self.icon = icon
        self.title = title
        self.isOn = isOn
        self.isEnabled = isEnabled
        self.action = action
    }
}

public struct InspectorQuickActions<More: View>: View {
    private let actions: [InspectorQuickAction]
    private let showsMore: Bool
    private let more: () -> More
    @State private var isMoreOpen = false

    public init(
        actions: [InspectorQuickAction],
        showsMore: Bool = false,
        @ViewBuilder more: @escaping () -> More
    ) {
        self.actions = actions
        self.showsMore = showsMore
        self.more = more
    }

    public var body: some View {
        QuickActionsLayout {
            ForEach(actions, id: \.title) { action in
                Button(action: action.action) {
                    tile(icon: action.icon, title: action.title, isOn: action.isOn)
                }
                .buttonStyle(.plain)
                .disabled(!action.isEnabled)
                .accessibilityAddTraits(action.isOn ? .isSelected : [])
            }
            if showsMore {
                ActionMenuSoleItem(content: more) { item in
                    Button(action: item.action) {
                        tile(icon: item.icon, title: item.title, isOn: false)
                    }
                    .buttonStyle(.plain)
                } many: {
                    Button { isMoreOpen.toggle() } label: {
                        tile(icon: IconKit.ellipsis, title: L10n.Common.more, isOn: isMoreOpen)
                    }
                    .buttonStyle(.plain)
                    .dsPopover(isPresented: $isMoreOpen, arrowEdge: .bottom) {
                        ActionMenuPanel(content: more)
                    }
                }
            }
        }
    }

    private var tileTitleFont: Typography.TextType {
        #if os(macOS)
            .caption(.semibold)
        #else
            .body3(.semibold)
        #endif
    }

    private func tile(icon: Image, title: String, isOn: Bool) -> some View {
        VStack(spacing: .space8) {
            icon
                .resizable()
                .scaledToFit()
                .regularSquare(.size16)
                .foregroundStyle(isOn ? Color.accentText : Color.primaryDS)
            Text(title)
                .type(tileTitleFont)
                .multilineTextAlignment(.center)
                .lineLimit(1)
                .minimumScaleFactor(InspectorMetrics.tileTitleMinScale)
                .padding(.horizontal, .space2)
        }
        .frame(maxWidth: .infinity)
        .regularMinHeight(points: InspectorMetrics.tileHeight)
        .regularGroupedRows()
        .contentShape(Rectangle())
    }
}

private struct QuickActionsLayout<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        #if os(iOS)
            QuickActionsGrid { content() }
        #else
            HStack(spacing: .space8, content: content)
        #endif
    }
}

#if os(iOS)
    private struct QuickActionsGrid: Layout {
        func rows(_ count: Int) -> [Range<Int>] {
            stride(from: 0, to: count, by: 2).map { $0 ..< min($0 + 2, count) }
        }

        func tileWidth(_ row: Range<Int>, in total: CGFloat) -> CGFloat {
            (total - CGFloat(row.count - 1) * .space8) / CGFloat(row.count)
        }

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
            let total = proposal.width ?? .zero
            let heights = rows(subviews.count).map { row in
                row
                    .map {
                        subviews[$0].sizeThatFits(ProposedViewSize(width: tileWidth(row, in: total), height: nil))
                            .height
                    }
                    .max() ?? .zero
            }
            return CGSize(width: total, height: heights.reduce(.zero, +) + CGFloat(max(heights.count - 1, 0)) * .space8)
        }

        func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
            var y = bounds.minY
            for row in rows(subviews.count) {
                let width = tileWidth(row, in: bounds.width)
                let height = row.map {
                    subviews[$0].sizeThatFits(ProposedViewSize(width: width, height: nil)).height
                }.max() ?? .zero
                for (column, index) in row.enumerated() {
                    subviews[index].place(
                        at: CGPoint(x: bounds.minX + CGFloat(column) * (width + .space8), y: y),
                        proposal: ProposedViewSize(width: width, height: height)
                    )
                }
                y += height + .space8
            }
        }
    }
#endif

extension InspectorQuickActions where More == EmptyView {
    init(actions: [InspectorQuickAction]) {
        self.init(actions: actions) { EmptyView() }
    }
}

#Preview("Inspector kit") {
    VStack(alignment: .leading, spacing: InspectorMetrics.sectionSpacing) {
        InspectorQuickActions(actions: [
            InspectorQuickAction(icon: IconKit.document, title: "Open") {},
            InspectorQuickAction(icon: IconKit.link, title: "Share") {},
            InspectorQuickAction(icon: IconKit.star, title: "Favorite", isOn: true) {},
            InspectorQuickAction(icon: IconKit.download, title: "Download", isEnabled: false) {},
        ], showsMore: true) {
            ActionMenuButton("Rename", icon: IconKit.rename) {}
        }
        InspectorGroup {
            InspectorRow("Kind", "PDF")
            InspectorRow("Size", "2.4 MB")
            InspectorRow("Where", "personal/Documents/Reports/2026", valueLineLimit: 2)
        }
        InspectorSectionHeader(title: "Versions", count: 2, actionTitle: "Delete All", isDestructive: true) {}
    }
    .padding(InspectorMetrics.padding)
    .frame(width: InspectorMetrics.width)
    .background(Color.regularCard)
}

#Preview("Inspector kit, largest text") {
    InspectorGroup {
        InspectorRow("Kind", "PDF")
        InspectorRow("Size", "2.4 MB")
    }
    .padding(InspectorMetrics.padding)
    .frame(width: InspectorMetrics.width)
    .background(Color.regularCard)
    .regularTextScale(TextScale.range.upperBound)
}
