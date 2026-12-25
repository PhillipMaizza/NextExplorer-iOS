import SwiftUI
#if os(iOS)
    import UIKit
#elseif os(macOS)
    import AppKit
#endif

public enum DSSheetHeight {
    public static let tallFraction: CGFloat = 0.9
}

/// Wraps `content` in a `ScrollView` and self measures it to drive `presentationDetents`:
/// measuring and feeding a height into
/// `presentationDetents` *after* a sheet is already presented doesn't reliably resize it, so
/// the outer container always accepts whatever size the sheet proposes while `content`
/// measures its own true, unconstrained size from the first frame.
///
/// Two modes:
/// * **Fixed** (`maxHeightFraction == nil`, the default): locks to the first non zero
///   measurement, never scrolls, one detent. For small sheets whose row count can't change
///   after presentation (browse sort).
/// * **Capped** (`maxHeightFraction` set): tracks every content size change so the sheet grows
///   as its content does, up to `maxHeightFraction` of the screen; past that `content`
///   scrolls above a pinned `footer` and `.large` becomes reachable. For sheets whose content
///   changes while open (the upload review list).
///
/// Either way there are no per piece pixel estimates: the rendered content (and footer) is
/// the source of truth, so it stays correct under Dynamic Type and long labels.
public struct DSDynamicHeightSheet<Content: View, Header: View, Footer: View>: View {
    /// Ignore capped mode measurement changes smaller than this: subpoint relayout churn
    /// (an icon mid `.contentTransition`) shouldn't repropose a detent.
    private static var changeThreshold: CGFloat {
        1
    }

    private enum Stop {
        case content
        case large
    }

    private static var surface: Color {
        #if os(iOS)
            .sheetBackground
        #else
            .backgroundPrimary
        #endif
    }

    private let maxHeightFraction: CGFloat?
    private let dragIndicator: Visibility?
    private let isResizable: Bool
    private let content: Content
    private let header: Header
    private let footer: Footer
    @State private var contentHeight: CGFloat = 0
    @State private var headerHeight: CGFloat = 0
    @State private var footerHeight: CGFloat = 0
    @State private var bottomInset: CGFloat = 0
    @State private var viewportHeight: CGFloat = 0
    @State private var stop = Stop.content
    @State private var detentHeight: CGFloat = 0
    @State private var settledHeight: CGFloat = 0
    /// A focused text field can sit under the keyboard once it covers the lower part of the
    /// sheet. While the keyboard is up, unlock scrolling (even if the content otherwise fits)
    /// so SwiftUI's own keyboard inset can scroll the field back into view.
    @State private var isKeyboardVisible = false
    @Environment(\.isDSCardSheet) private var isCardSheet

    public init(
        maxHeightFraction: CGFloat? = nil,
        dragIndicator: Visibility? = nil,
        isResizable: Bool = true,
        @ViewBuilder content: () -> Content,
        @ViewBuilder header: () -> Header,
        @ViewBuilder footer: () -> Footer
    ) {
        self.maxHeightFraction = maxHeightFraction
        self.dragIndicator = dragIndicator
        self.isResizable = isResizable
        self.content = content()
        self.header = header()
        self.footer = footer()
    }

    /// Height of the window the app is actually in. `UIScreen.main` is deprecated on iOS 18
    /// and wrong under multitasking or on a foldable's other panel.
    @MainActor
    private static var screenHeight: CGFloat {
        #if os(macOS)
            NSApp.keyWindow?.screen?.visibleFrame.height ?? NSScreen.main?.visibleFrame.height ?? 800
        #else
            ActiveWindowScene.bounds?.height ?? 800
        #endif
    }

    private var capHeight: CGFloat? {
        maxHeightFraction.map { Self.screenHeight * $0 }
    }

    private var contentAllowance: CGFloat? {
        capHeight.map { max(0, $0 - headerHeight - footerHeight - bottomInset) }
    }

    private var isOverflowing: Bool {
        guard let contentAllowance else { return false }
        return contentHeight > contentAllowance
    }

    private var isScrollable: Bool {
        isOverflowing || (viewportHeight > 0 && contentHeight > viewportHeight + Self.changeThreshold)
    }

    private var resolvedHeight: CGFloat {
        let visibleContent = contentAllowance.map { min(contentHeight, $0) } ?? contentHeight
        return visibleContent + headerHeight + footerHeight + detentInset
    }

    private var detentInset: CGFloat {
        if #available(iOS 26, macOS 26, *) {
            0
        } else {
            bottomInset
        }
    }

    private var hasLargeDetent: Bool {
        maxHeightFraction != nil && isResizable
    }

    private var detents: Set<PresentationDetent> {
        guard detentHeight > 0 else { return [.medium] }
        return hasLargeDetent ? [.height(detentHeight), .large] : [.height(detentHeight)]
    }

    private var selectedDetent: PresentationDetent {
        guard detentHeight > 0 else { return .medium }
        return stop == .large && hasLargeDetent ? .large : .height(detentHeight)
    }

    /// A bare `GeometryReader` in the bottom `safeAreaInset` reports the whole inset region
    /// rather than a zero height when there's nothing to measure, which then inflates the
    /// detent toward full screen. Skip the footer plumbing entirely when no footer was given.
    private var hasFooter: Bool {
        Footer.self != EmptyView.self
    }

    private var hasHeader: Bool {
        Header.self != EmptyView.self
    }

    private var measuredContent: some View {
        ScrollView {
            content.measuredHeight(updateContentHeight)
        }
        #if os(macOS)
        // A Mac sheet can't outgrow its window, so its content always scrolls when the
        // window is shorter than it.
        .scrollDisabled(false)
        #else
        .scrollDisabled(!isScrollable && !isKeyboardVisible)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { viewportHeight = $0 }
        #endif
        #if os(iOS)
        .scrollDismissesKeyboard(.interactively)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            isKeyboardVisible = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            isKeyboardVisible = false
        }
        #endif
    }

    @ViewBuilder
    private var footedContent: some View {
        if hasFooter {
            VStack(spacing: 0) {
                measuredContent
                    .overlay(alignment: .bottom) {
                        if isScrollable {
                            DSBottomFade(color: Self.surface)
                        }
                    }
                footer.measuredHeight { footerHeight = $0 }
            }
        } else {
            measuredContent
        }
    }

    public var body: some View {
        Group {
            if hasHeader {
                footedContent.safeAreaInset(edge: .top, spacing: 0) {
                    header
                        .measuredHeight { headerHeight = $0 }
                        .background(Self.surface)
                }
            } else {
                footedContent
            }
        }
        // A system sheet sizes itself from the detents; a `dsSheet` card has no detents, so it
        // caps its own height (the scroll view would otherwise fill the screen).
        .frame(maxHeight: isCardSheet ? resolvedHeight : nil)
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { bottomInset = $0 }
        #if os(iOS)
            // Down under the home indicator too, or the bottom edge shows a lighter band.
            .background(Self.surface.ignoresSafeArea())
            .presentationBackground(Self.surface)
        #elseif os(macOS)
            .background(Self.surface)
        #endif
            .onChange(of: resolvedHeight, initial: true) { _, height in
                // Set during layout or while content animates, the new height is ignored.
                DispatchQueue.main.async { resize(to: height) }
            }
            .presentationDetents(
                detents,
                selection: Binding(get: { selectedDetent }, set: { stop = $0 == .large ? .large : .content })
            )
            .presentationDragIndicator(dragIndicator ?? (hasLargeDetent ? .visible : .hidden))
    }

    private func resize(to height: CGFloat) {
        guard detentHeight > 0 else {
            detentHeight = height
            return
        }
        withAnimation(DSMotion.stateFade) { settledHeight = height } completion: { detentHeight = settledHeight }
    }

    /// Fixed mode locks `contentHeight` on the first non zero reading and ignores every later
    /// change: row count never changes there, so later fluctuation is incidental relayout
    /// that made the sheet visibly bounce. Capped mode tracks meaningful changes so the sheet
    /// follows its content.
    private func updateContentHeight(_ measured: CGFloat) {
        guard measured > 0 else { return }
        if maxHeightFraction == nil {
            guard contentHeight == 0 else { return }
        } else {
            guard abs(measured - contentHeight) >= Self.changeThreshold else { return }
        }
        contentHeight = measured
    }
}

public extension DSDynamicHeightSheet where Header == EmptyView {
    init(
        maxHeightFraction: CGFloat? = nil,
        dragIndicator: Visibility? = nil,
        isResizable: Bool = true,
        @ViewBuilder content: () -> Content,
        @ViewBuilder footer: () -> Footer
    ) {
        self.init(
            maxHeightFraction: maxHeightFraction,
            dragIndicator: dragIndicator,
            isResizable: isResizable,
            content: content,
            header: { EmptyView() },
            footer: footer
        )
    }
}

public extension DSDynamicHeightSheet where Header == EmptyView, Footer == EmptyView {
    init(
        maxHeightFraction: CGFloat? = nil,
        dragIndicator: Visibility? = nil,
        isResizable: Bool = true,
        @ViewBuilder content: () -> Content
    ) {
        self.init(
            maxHeightFraction: maxHeightFraction,
            dragIndicator: dragIndicator,
            isResizable: isResizable,
            content: content,
            header: { EmptyView() },
            footer: { EmptyView() }
        )
    }
}

#Preview {
    Color.clear.sheet(isPresented: .constant(true)) {
        DSDynamicHeightSheet {
            Text(verbatim: "Sheet content that sizes the sheet to fit.")
                .padding(.space24)
        } footer: {
            Text(verbatim: "Footer").padding(.space24)
        }
    }
}

private extension View {
    func measuredHeight(_ report: @escaping (CGFloat) -> Void) -> some View {
        background(
            GeometryReader { proxy in
                Color.clear
                    .onAppear { report(proxy.size.height) }
                    .onChange(of: proxy.size.height) { _, newValue in report(newValue) }
            }
        )
    }
}
