import SwiftUI

public extension View {
    func dsPopover(
        isPresented: Binding<Bool>,
        attachmentAnchor: PopoverAttachmentAnchor = .rect(.bounds),
        arrowEdge: Edge = .bottom,
        toolbarItemID: String? = nil,
        @ViewBuilder content: @escaping () -> some View
    ) -> some View {
        modifier(DSPopoverModifier(
            isPresented: isPresented,
            attachmentAnchor: attachmentAnchor,
            arrowEdge: arrowEdge,
            toolbarItemID: toolbarItemID,
            popover: content
        ))
    }
}

private struct DSPopoverModifier<Popover: View>: ViewModifier {
    @Binding var isPresented: Bool
    let attachmentAnchor: PopoverAttachmentAnchor
    let arrowEdge: Edge
    let toolbarItemID: String?
    let popover: () -> Popover

    #if os(iOS)
        @Environment(\.isInDSPopoverPanel) private var isInPanel
        @State private var anchor = CGRect.zero
        @State private var isCoverShown = false
        @Environment(\.colorScheme) private var colorScheme
        @Environment(\.dynamicTypeSize) private var dynamicTypeSize
        @Environment(\.layoutDirection) private var layoutDirection
        @Environment(\.locale) private var locale
        @Environment(\.isRegularLayout) private var isRegularLayout
    #endif

    func body(content: Content) -> some View {
        #if os(iOS)
            if isInPanel {
                VStack(alignment: .leading, spacing: Metrics.gap) {
                    content
                    if isPresented {
                        popover()
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.macRow, in: Metrics.innerShape)
                            .transition(.opacity)
                    }
                }
                .animation(DSMotion.stateFade, value: isPresented)
            } else {
                content
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { anchor = $0 }
                    .background {
                        OverFullScreenCover(isPresented: isCoverShown, toolbarItemID: toolbarItemID) { toolbarFrame in
                            DSPopoverLayer(
                                anchor: toolbarFrame ?? anchor,
                                alignment: alignment,
                                isPresented: isPresented,
                                onDismiss: { isPresented = false },
                                onHidden: { setCover(false) },
                                content: popover
                            )
                            .environment(\.colorScheme, colorScheme)
                            .environment(\.dynamicTypeSize, dynamicTypeSize)
                            .environment(\.layoutDirection, layoutDirection)
                            .environment(\.locale, locale)
                            .environment(\.isRegularLayout, isRegularLayout)
                        }
                    }
                    .onChange(of: isPresented, initial: true) { _, presented in
                        if presented {
                            setCover(true)
                        }
                    }
            }
        #else
            content.popover(
                isPresented: $isPresented,
                attachmentAnchor: attachmentAnchor,
                arrowEdge: arrowEdge,
                content: popover
            )
        #endif
    }

    #if os(iOS)
        private var alignment: HorizontalAlignment {
            guard case let .point(point) = attachmentAnchor else { return .center }
            if point.x >= UnitPoint.trailing.x {
                return .trailing
            }
            return point.x <= UnitPoint.leading.x ? .leading : .center
        }

        private func setCover(_ isShown: Bool) {
            withTransaction(\.disablesAnimations, true) { isCoverShown = isShown }
        }
    #endif
}

#if os(iOS)
    private enum Metrics {
        static let gap: CGFloat = .space8
        static let margin: CGFloat = .space16
        static let shadowRadius: CGFloat = .space24
        static let shadowY: CGFloat = .space8
        static let shadowOpacity: Double = 0.18
        static let enterScale: CGFloat = 0.96
        static let shape = RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
        static let innerShape = RoundedRectangle(cornerRadius: .radiusSmall, style: .continuous)
    }

    extension EnvironmentValues {
        @Entry var isInDSPopoverPanel = false
        @Entry var closeDSPopover: DSPopoverCloser?
    }

    struct DSPopoverCloser {
        let close: @MainActor (_ then: @escaping () -> Void) -> Void

        @MainActor
        func callAsFunction(_ then: @escaping () -> Void) {
            close(then)
        }
    }

    private struct DSPopoverLayer<Content: View>: View {
        let anchor: CGRect
        let alignment: HorizontalAlignment
        let isPresented: Bool
        let onDismiss: () -> Void
        let onHidden: () -> Void
        @ViewBuilder let content: () -> Content

        @State private var isPanelShown = false
        @Environment(\.closeDSPopover) private var closeHost

        var body: some View {
            GeometryReader { proxy in
                let origin = proxy.frame(in: .global).origin
                ZStack(alignment: .topLeading) {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture(perform: onDismiss)
                        .accessibilityHidden(true)
                    if isPanelShown {
                        DSPopoverPlacement(
                            anchor: anchor.offsetBy(dx: -origin.x, dy: -origin.y),
                            alignment: alignment
                        ) {
                            panel
                        }
                        .transition(.scale(scale: Metrics.enterScale).combined(with: .opacity))
                    }
                }
            }
            .ignoresSafeArea()
            .onEscape(perform: onDismiss)
            .accessibilityAction(.escape, onDismiss)
            .onDisappear {
                onDismiss()
                onHidden()
            }
            .onChange(of: isPresented, initial: true) { _, presented in
                withAnimation(DSMotion.stateFade) { isPanelShown = presented }
            }
            .task(id: isPresented) {
                guard !isPresented,
                      await (try? DSMotion.waitForStep(.seconds(DSMotion.stateFadeDuration))) != nil else { return }
                onHidden()
            }
        }

        private var panel: some View {
            content()
                .background(Color.macCard, in: Metrics.shape)
                .overlay(Metrics.shape.strokeBorder(Color.macLine))
                .clipShape(Metrics.shape)
                .shadow(
                    color: .black.opacity(Metrics.shadowOpacity),
                    radius: Metrics.shadowRadius,
                    y: Metrics.shadowY
                )
                .environment(\.isInDSPopoverPanel, true)
                .environment(\.closeDSPopover, DSPopoverCloser(close: close))
        }

        private func close(then action: @escaping () -> Void) {
            onDismiss()
            onHidden()
            if let closeHost {
                closeHost(action)
            } else {
                action()
            }
        }
    }

    private struct OverFullScreenCover<Cover: View>: UIViewRepresentable {
        let isPresented: Bool
        let toolbarItemID: String?
        @ViewBuilder let cover: (CGRect?) -> Cover

        func makeUIView(context _: Context) -> UIView {
            let view = UIView()
            view.isUserInteractionEnabled = false
            return view
        }

        func updateUIView(_ view: UIView, context: Context) {
            context.coordinator.update(from: view, isPresented: isPresented, toolbarItemID: toolbarItemID, cover: cover)
        }

        func makeCoordinator() -> Coordinator {
            Coordinator()
        }

        static func dismantleUIView(_: UIView, coordinator: Coordinator) {
            coordinator.close()
        }

        @MainActor
        final class Coordinator {
            private enum Phase {
                case hidden
                case shown(UIHostingController<ClosableCover<Cover>>)
                case closing
            }

            private var phase = Phase.hidden
            private var toolbarFrame: CGRect?
            private var pendingAction: (() -> Void)?

            func update(
                from view: UIView,
                isPresented: Bool,
                toolbarItemID: String?,
                cover: (CGRect?) -> Cover
            ) {
                guard isPresented else {
                    close()
                    return
                }
                switch phase {
                case .closing:
                    return
                case let .shown(host) where host.presentingViewController != nil:
                    host.rootView = closable(cover(toolbarFrame))
                    return
                case .shown, .hidden:
                    break
                }
                guard let window = view.window ?? ActiveWindowScene.current?.keyWindow,
                      var presenter = window.rootViewController
                else {
                    return
                }
                toolbarFrame = view.window == nil
                    ? toolbarItemID.flatMap { Self.frame(ofBarItem: $0, in: window) }
                    : nil
                while let next = presenter.presentedViewController, !next.isBeingDismissed {
                    presenter = next
                }
                let host = UIHostingController(rootView: closable(cover(toolbarFrame)))
                host.modalPresentationStyle = .overFullScreen
                host.view.backgroundColor = .clear
                presenter.present(host, animated: false)
                phase = .shown(host)
            }

            func close() {
                if case let .shown(host) = phase {
                    host.dismiss(animated: false)
                }
                phase = .hidden
            }

            private func close(then action: @escaping () -> Void) {
                guard case let .shown(host) = phase else {
                    action()
                    return
                }
                phase = .closing
                pendingAction = action
                host.dismiss(animated: false) { [weak self] in self?.runPendingAction() }
            }

            private func runPendingAction() {
                let action = pendingAction
                pendingAction = nil
                action?()
            }

            private func closable(_ cover: Cover) -> ClosableCover<Cover> {
                ClosableCover(cover: cover) { [weak self] action in
                    guard let self else { return action() }
                    close(then: action)
                }
            }

            private static func frame(ofBarItem id: String, in window: UIWindow) -> CGRect? {
                navigationBars(in: window)
                    .flatMap { $0.items ?? [] }
                    .flatMap(barItems)
                    .first { $0.accessibilityIdentifier == id }?
                    .frame(in: window)
            }

            private static func barItems(of item: UINavigationItem) -> [UIBarButtonItem] {
                let groups = item.leadingItemGroups + item.centerItemGroups + item.trailingItemGroups
                return (item.leftBarButtonItems ?? []) + (item.rightBarButtonItems ?? [])
                    + groups.flatMap(\.barButtonItems)
            }

            private static func navigationBars(in view: UIView) -> [UINavigationBar] {
                if let bar = view as? UINavigationBar {
                    return [bar]
                }
                return view.subviews.flatMap { navigationBars(in: $0) }
            }
        }
    }

    private struct ClosableCover<Cover: View>: View {
        let cover: Cover
        let close: @MainActor (_ then: @escaping () -> Void) -> Void

        var body: some View {
            cover.environment(\.closeDSPopover, DSPopoverCloser(close: close))
        }
    }

    private struct DSPopoverPlacement: Layout {
        let anchor: CGRect
        let alignment: HorizontalAlignment

        func sizeThatFits(proposal: ProposedViewSize, subviews _: Subviews, cache _: inout ()) -> CGSize {
            proposal.replacingUnspecifiedDimensions()
        }

        func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
            guard let panel = subviews.first else { return }
            let size = panel.sizeThatFits(.unspecified)
            let below = anchor.maxY + Metrics.gap
            let above = anchor.minY - Metrics.gap - size.height
            let fitsBelow = below + size.height <= bounds.height - Metrics.margin
            let y = fitsBelow || above < Metrics.margin ? below : above
            let x: CGFloat = switch alignment {
            case .leading: anchor.minX
            case .trailing: anchor.maxX - size.width
            default: anchor.midX - size.width / 2
            }
            let clampedX = min(max(x, Metrics.margin), bounds.width - Metrics.margin - size.width)
            panel.place(
                at: CGPoint(x: bounds.minX + clampedX, y: bounds.minY + y),
                proposal: ProposedViewSize(size)
            )
        }
    }

    private struct DSPopoverPreview: View {
        @State var isPresented: Bool

        var body: some View {
            VStack {
                Button { isPresented.toggle() } label: { Text(verbatim: "Expires") }
                    .dsPopover(isPresented: $isPresented, attachmentAnchor: .point(.trailing), arrowEdge: .top) {
                        Text(verbatim: "Never")
                            .type(.body2(.regular))
                            .padding(.space16)
                    }
                Spacer()
            }
            .padding(.space48)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.macChrome)
        }
    }

    #Preview("Open") {
        DSPopoverPreview(isPresented: true)
    }

    #Preview("Open, dark") {
        DSPopoverPreview(isPresented: true)
            .preferredColorScheme(.dark)
    }

    #Preview("Closed") {
        DSPopoverPreview(isPresented: false)
    }
#endif
