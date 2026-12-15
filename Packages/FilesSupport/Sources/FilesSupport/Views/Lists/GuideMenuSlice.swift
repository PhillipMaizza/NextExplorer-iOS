#if os(iOS)
    import DesignSystem
    import SwiftUI

    private enum Metrics {
        static let rowHeight: CGFloat = .size48
        static let inset: CGFloat = .space8
        static let panelRadius: CGFloat = .radiusCard
        static let iconSize: CGFloat = .size20
    }

    struct GuideMenuSlice: View {
        let lit: TouchMenuAction

        private var rows: [TouchMenuAction] {
            let actions = lit.menuSlice.compactMap { entry -> TouchMenuAction? in
                if case let .action(action) = entry {
                    action
                } else {
                    nil
                }
            }
            guard let at = actions.firstIndex(of: lit) else { return [lit] }
            return Array(actions[max(0, at - 1) ... min(actions.count - 1, at + 1)])
        }

        var body: some View {
            VStack(spacing: .zero) {
                ForEach(rows, id: \.self) { action in
                    HStack(spacing: .space12) {
                        action.icon
                            .resizable()
                            .scaledToFit()
                            .frame(width: Metrics.iconSize, height: Metrics.iconSize)
                        Text(action.title)
                            .type(.body2(action == lit ? .semibold : .regular))
                        Spacer(minLength: .zero)
                    }
                    .foregroundStyle(action.tint)
                    .padding(.horizontal, .space12)
                    .frame(minHeight: Metrics.rowHeight)
                    .background {
                        if action == lit {
                            RoundedRectangle(cornerRadius: Metrics.panelRadius, style: .continuous)
                                .fill(Color.primaryDS.opacity(.opacityFaint))
                        }
                    }
                }
            }
            .padding(Metrics.inset)
            .background {
                RoundedRectangle(cornerRadius: Metrics.panelRadius, style: .continuous)
                    .fill(Color.backgroundPrimary)
                    .elevation(.level4)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    #Preview("Menu slice") {
        VStack(spacing: .space16) {
            GuideMenuSlice(lit: .favorite)
            GuideMenuSlice(lit: .shareLink)
            GuideMenuSlice(lit: .offline)
        }
        .padding(.space24)
    }
#endif
