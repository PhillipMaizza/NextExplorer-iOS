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
        @Environment(\.screen) private var screen
    #endif

    func body(content: Content) -> some View {
        #if os(iOS)
            if isInPanel {
                VStack(alignment: .leading, spacing: .space8) {
                    content
                    if isPresented {
                        popover()
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.regularRow, in: Metrics.innerShape)
                            .transition(.opacity)
                    }
                }
                .animation(DSMotion.stateFade, value: isPresented)
            } else {
                content
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { anchor = $0 }
                    .background {
                        OverFullScreenCover(isPresented: isCoverShown, toolbarItemID: toolbarItemID) {
                            coverLayer($0)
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

        private func coverLayer(_ toolbarFrame: CGRect?) -> some View {
            DSPopoverLayer(
                anchor: toolbarFrame?.asToolbarButton ?? anchor,
                alignment: alignment,
                gap: toolbarItemID == nil ? Metrics.gap : Metrics.toolbarGap,
                isPinnedToRightEdge: toolbarFrame != nil && layoutDirection == .leftToRight,
                isPresented: isPresented,
                onDismiss: { isPresented = false },
                onHidden: { setCover(false) },
                content: popover
            )
            .environment(\.colorScheme, colorScheme)
            .environment(\.dynamicTypeSize, dynamicTypeSize)
            .environment(\.layoutDirection, layoutDirection)
            .environment(\.locale, locale)
            .environment(\.screen, screen)
        }

        private func setCover(_ isShown: Bool) {
            withTransaction(\.disablesAnimations, true) { isCoverShown = isShown }
        }
    #endif
}

#if os(iOS)
    private enum Metrics {
        static let enterScale: CGFloat = 0.96
        static let gap: CGFloat = .space8
        static let toolbarGap: CGFloat = .space16
        static let toolbarButtonHeight: CGFloat = .size48
        static let shape = RoundedRectangle(cornerRadius: .radiusLarge, style: .continuous)
        static let innerShape = RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous)
    }

    private extension CGRect {
        var asToolbarButton: CGRect {
            insetBy(dx: .zero, dy: (height - Metrics.toolbarButtonHeight) / 2)
        }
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
        let gap: CGFloat
        let isPinnedToRightEdge: Bool
        let isPresented: Bool
        let onDismiss: () -> Void
        let onHidden: () -> Void
        @ViewBuilder let content: () -> Content

        @State private var isPanelShown = false
        @State private var openedWidth: CGFloat?
        @Environment(\.closeDSPopover) private var closeHost

        var body: some View {
            GeometryReader { proxy in
                let origin = proxy.frame(in: .global).origin
                let width = proxy.size.width
                let widthChange = isPinnedToRightEdge ? width - (openedWidth ?? width) : .zero
                ZStack(alignment: .topLeading) {
                    PageDim()
                        .opacity(isPanelShown ? 1 : 0)
                        .allowsHitTesting(false)
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture(perform: onDismiss)
                        .accessibilityHidden(true)
                    if isPanelShown {
                        DSPopoverPlacement(
                            anchor: anchor.offsetBy(dx: widthChange - origin.x, dy: -origin.y),
                            alignment: alignment,
                            gap: gap
                        ) {
                            panel
                        }
                        .transition(.scale(scale: Metrics.enterScale).combined(with: .opacity))
                    }
                }
                .onAppear { openedWidth = width }
            }
            .ignoresSafeArea(.container)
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
                .background(Color.regularCard, in: Metrics.shape)
                .overlay(Metrics.shape.strokeBorder(Color.regularLine))
                .clipShape(Metrics.shape)
                .elevation(.popover)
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

    private struct DSPopoverPlacement: Layout {
        let anchor: CGRect
        let alignment: HorizontalAlignment
        let gap: CGFloat

        func sizeThatFits(proposal: ProposedViewSize, subviews _: Subviews, cache _: inout ()) -> CGSize {
            proposal.replacingUnspecifiedDimensions()
        }

        func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
            guard let panel = subviews.first else { return }
            var size = panel.sizeThatFits(.unspecified)
            let below = anchor.maxY + gap
            let above = anchor.minY - gap - size.height
            let fitsBelow = below + size.height <= bounds.height - .space16
            let lowest = bounds.height - .space16 - size.height
            let y = fitsBelow || above < .space16 ? below : min(above, max(lowest, .space16))
            size.height = min(size.height, max(bounds.height - .space16 - y, .zero))
            let x: CGFloat = switch alignment {
            case .leading: anchor.minX
            case .trailing: anchor.maxX - size.width
            default: anchor.midX - size.width / 2
            }
            let clampedX = min(max(x, .space16), bounds.width - .space16 - size.width)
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
            .background(Color.regularChrome)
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
