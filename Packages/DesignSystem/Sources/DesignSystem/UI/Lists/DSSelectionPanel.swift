#if os(iOS)
    import SwiftUI

    private enum Metrics {
        static let icon: CGFloat = .size24
        static let itemWidth: CGFloat = .size72
        static let titleLines = 2
        static let dividerHeight: CGFloat = .size40
        static let listCornerRadius: CGFloat = .size40
        static let shadowOpacity = 0.1
        static let maxHomeIndicatorInset: CGFloat = 34
        static let maxListHeight: CGFloat = 360
        static let maxLandscapeListHeight: CGFloat = 160
    }

    public struct DSPanelAction: Identifiable {
        public enum Trigger {
            case run(() -> Void)
            case share([URL])
        }

        let title: String
        let accessibilityTitle: String
        let icon: Image
        let role: ButtonRole?
        let isEnabled: Bool
        let identifier: String
        let trigger: Trigger

        public var id: String {
            accessibilityTitle
        }

        public init(
            _ title: String,
            accessibilityTitle: String? = nil,
            icon: Image,
            role: ButtonRole? = nil,
            isEnabled: Bool = true,
            identifier: String = "",
            trigger: Trigger
        ) {
            self.title = title
            self.accessibilityTitle = accessibilityTitle ?? title
            self.icon = icon
            self.role = role
            self.isEnabled = isEnabled
            self.identifier = identifier
            self.trigger = trigger
        }
    }

    public extension View {
        func selectionPanel(_ actions: [DSPanelAction]) -> some View {
            modifier(SelectionPanelInset(actions: actions))
        }
    }

    private struct SelectionPanelInset: ViewModifier {
        let actions: [DSPanelAction]
        @Environment(\.isRegularLayout) private var isRegularLayout
        @State private var homeIndicatorInset: CGFloat = .zero

        private var isShown: Bool {
            !isRegularLayout && !actions.isEmpty
        }

        func body(content: Content) -> some View {
            content
                .safeAreaInset(edge: .bottom, spacing: .zero) {
                    if isShown {
                        DSSelectionPanel(actions: actions)
                            .padding(.bottom, .space24 - homeIndicatorInset)
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                                DSToastPresenter.shared.panelHeight = $0
                            }
                            .onDisappear { DSToastPresenter.shared.panelHeight = .zero }
                            .transition(.dsSlide(from: .bottom))
                    }
                }
                .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: {
                    homeIndicatorInset = min($0, Metrics.maxHomeIndicatorInset)
                }
                .animation(DSMotion.selectModeStep, value: isShown)
        }
    }

    struct DSSelectionPanel: View {
        let actions: [DSPanelAction]
        @Environment(\.dynamicTypeSize) private var dynamicTypeSize
        @Environment(\.verticalSizeClass) private var verticalSizeClass
        @Environment(\.colorScheme) private var colorScheme
        @State private var listHeight: CGFloat = .zero

        private var isLandscape: Bool {
            verticalSizeClass == .compact
        }

        var body: some View {
            if dynamicTypeSize.isAccessibilitySize {
                raised(list, in: RoundedRectangle(cornerRadius: Metrics.listCornerRadius, style: .continuous))
            } else {
                raised(row, in: Capsule())
            }
        }

        private func raised(_ content: some View, in shape: some InsettableShape) -> some View {
            content
                .clipShape(shape)
                .background {
                    shape
                        .fill(Color.backgroundSecondary)
                        .elevation(colorScheme == .dark ? .level0 : .level8, alpha: Metrics.shadowOpacity)
                }
                .overlay(shape.strokeBorder(Color.secondaryDS.opacity(.opacityFaint), lineWidth: .borderWidthHairline))
                .padding(.horizontal, .space8)
        }

        private var row: some View {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: .zero) {
                    ForEach(actions, content: item)
                }
                HStack(spacing: .space8) {
                    ScrollView(.horizontal) {
                        HStack(alignment: .top, spacing: .zero) {
                            ForEach(actions.filter { $0.role != .destructive }, content: item)
                        }
                    }
                    .scrollIndicators(.hidden)
                    .contentMargins(.trailing, .space24, for: .scrollContent)
                    .mask {
                        HStack(spacing: .zero) {
                            Color.black
                            LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                                .frame(width: .space24)
                        }
                    }
                    ForEach(actions.filter { $0.role == .destructive }) { action in
                        Divider().frame(height: Metrics.dividerHeight)
                        item(action).frame(width: Metrics.itemWidth)
                    }
                }
            }
            .padding(.horizontal, .space16)
            .padding(.vertical, .space16)
        }

        private func item(_ action: DSPanelAction) -> some View {
            SelectionPanelButton(action: action) {
                VStack(spacing: .space8) {
                    icon(action)
                    Text(action.title)
                        .type(.body3(.regular))
                        .lineLimit(Metrics.titleLines)
                        .multilineTextAlignment(.center)
                }
                .frame(minWidth: Metrics.itemWidth, idealWidth: Metrics.itemWidth, maxWidth: .infinity)
                .frame(minHeight: .size44, alignment: .top)
            }
        }

        private var list: some View {
            ScrollView {
                VStack(spacing: .zero) {
                    ForEach(actions) { action in
                        SelectionPanelButton(action: action) {
                            HStack(spacing: .space16) {
                                icon(action)
                                Text(action.title)
                                    .type(.body2(.regular))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .frame(minHeight: .size44)
                        }
                    }
                }
                .padding(.space16)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { listHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: DSPanelListHeight.shown(
                content: listHeight,
                rows: actions.count,
                limit: isLandscape ? Metrics.maxLandscapeListHeight : Metrics.maxListHeight
            ))
        }

        private func icon(_ action: DSPanelAction) -> some View {
            action.icon.iconFrame(Metrics.icon)
        }
    }

    enum DSPanelListHeight {
        static let inset: CGFloat = .space16

        static func shown(content: CGFloat, rows: Int, limit: CGFloat) -> CGFloat {
            guard content > limit, rows > 0 else { return content }
            let row = (content - inset * 2) / CGFloat(rows)
            let whole = ((limit - inset) / row - 0.5).rounded(.down)
            return inset + (max(whole, 1) + 0.5) * row
        }
    }

    private struct SelectionPanelButton<Label: View>: View {
        let action: DSPanelAction
        @ViewBuilder let label: Label

        var body: some View {
            Group {
                switch action.trigger {
                case let .run(run):
                    Button(role: action.role, action: run) { tappableLabel }
                case let .share(urls):
                    ShareLink(items: urls) { tappableLabel }
                }
            }
            .buttonStyle(DSPressableButtonStyle())
            .disabled(!action.isEnabled)
            .accessibilityLabel(action.accessibilityTitle)
            .accessibilityIdentifier(action.identifier)
        }

        private var tappableLabel: some View {
            label
                .foregroundStyle(color)
                .contentShape(Rectangle())
        }

        private var color: Color {
            action.role == .destructive ? .negative : .primaryDS
        }
    }

    @MainActor let previewSelectionActions = [
        DSPanelAction("Move", icon: IconKit.move, trigger: .run {}),
        DSPanelAction("Copy", icon: IconKit.copy, trigger: .run {}),
        DSPanelAction("Save", icon: IconKit.download, trigger: .run {}),
        DSPanelAction("Remove from Offline", icon: IconKit.availableOffline, trigger: .run {}),
        DSPanelAction("Favorite", icon: IconKit.star, isEnabled: false, trigger: .run {}),
        DSPanelAction("Delete", icon: IconKit.delete, role: .destructive, trigger: .run {}),
    ]

    #Preview("Six actions") {
        Color.backgroundPrimary.selectionPanel(previewSelectionActions)
    }

    #Preview("Two actions, dark") {
        Color.backgroundPrimary.selectionPanel(Array(previewSelectionActions.suffix(2)))
            .preferredColorScheme(.dark)
    }

    #Preview("Large text") {
        Color.backgroundPrimary.selectionPanel(previewSelectionActions)
            .dynamicTypeSize(.accessibility3)
    }
#endif
