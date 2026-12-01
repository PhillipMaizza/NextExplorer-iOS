import SwiftUI

public extension View {
    func dsPopover(
        isPresented: Binding<Bool>,
        attachmentAnchor: PopoverAttachmentAnchor = .rect(.bounds),
        arrowEdge: Edge = .bottom,
        @ViewBuilder content: @escaping () -> some View
    ) -> some View {
        modifier(DSPopoverModifier(
            isPresented: isPresented,
            attachmentAnchor: attachmentAnchor,
            arrowEdge: arrowEdge,
            popover: content
        ))
    }
}

private struct DSPopoverModifier<Popover: View>: ViewModifier {
    @Binding var isPresented: Bool
    let attachmentAnchor: PopoverAttachmentAnchor
    let arrowEdge: Edge
    let popover: () -> Popover

    #if os(iOS)
        @Environment(\.isInDSPopoverPanel) private var isInPanel
        @State private var anchor = CGRect.zero
        @State private var isCoverShown = false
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
                    .fullScreenCover(isPresented: $isCoverShown) {
                        DSPopoverLayer(
                            anchor: anchor,
                            alignment: alignment,
                            isPresented: isPresented,
                            onDismiss: { isPresented = false },
                            onHidden: { setCover(false) },
                            content: popover
                        )
                        .presentationBackground(.clear)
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
    }

    private struct DSPopoverLayer<Content: View>: View {
        let anchor: CGRect
        let alignment: HorizontalAlignment
        let isPresented: Bool
        let onDismiss: () -> Void
        let onHidden: () -> Void
        @ViewBuilder let content: () -> Content

        @State private var isPanelShown = false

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
