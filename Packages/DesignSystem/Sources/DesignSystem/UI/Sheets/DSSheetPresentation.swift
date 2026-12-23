import SwiftUI

private enum Constants {
    static let dimOpacity: Double = 0.3
    @MainActor static var presentAnimation: Animation {
        DSMotion.sheetPresent
    }

    @MainActor static var dismissAnimation: Animation {
        DSMotion.sheetDismiss
    }
}

public extension EnvironmentValues {
    /// True while a card sheet is hosted as a floating `dsSheet` card instead of a system sheet.
    @Entry var isDSCardSheet = false
    @Entry var routesToastsToPane = false
}

public extension View {
    /// Presents a card sheet (`DSDynamicHeightSheet`, `DSAlertSheet`). A plain system sheet
    /// everywhere except iPhone Duo: an iPhone sheet always spans the whole window, there
    /// running under the vertical bar and stretching across the open or landscape panel, so it
    /// shows as a floating card inside the content area instead, at most `sheetCardMaxWidth`
    /// wide. Tapping outside sets the binding false, so a prompt with a no op setter stays modal.
    func dsSheet(
        isPresented: Binding<Bool>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> some View
    ) -> some View {
        modifier(DSSheetModifier(isPresented: isPresented, onDismiss: onDismiss, sheetContent: content))
    }

    func dsSheet<Item: Identifiable>(
        item: Binding<Item?>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping (Item) -> some View
    ) -> some View {
        modifier(DSItemSheetModifier(item: item, onDismiss: onDismiss, sheetContent: content))
    }
}

@MainActor
private var shouldUseCardSheet: Bool {
    OrientationLock.shared.isFoldable
}

private struct DSSheetModifier<SheetContent: View>: ViewModifier {
    @Binding var isPresented: Bool
    let onDismiss: (() -> Void)?
    let sheetContent: () -> SheetContent

    @State private var card = DSCardSheetState()

    func body(content: Content) -> some View {
        if shouldUseCardSheet {
            content
                .fullScreenCover(isPresented: $card.coverBinding, onDismiss: onDismiss) {
                    DSCardSheetHost(isCardShown: $card.isCardShown, onBackgroundTap: { isPresented = false }) {
                        sheetContent()
                    }
                }
                .onChange(of: isPresented, initial: true) { _, presented in
                    DSCardSheetState.update($card, presented: presented)
                }
                .onChange(of: card.phase) { _, phase in
                    if phase == .hidden {
                        isPresented = false
                    }
                }
        } else {
            content
                .sheet(isPresented: $isPresented, onDismiss: onDismiss) {
                    sheetContent()
                        .environment(\.routesToastsToPane, false)
                        .environment(\.askBeforeClosing, nil)
                }
        }
    }
}

private struct DSItemSheetModifier<Item: Identifiable, SheetContent: View>: ViewModifier {
    @Binding var item: Item?
    let onDismiss: (() -> Void)?
    let sheetContent: (Item) -> SheetContent

    @State private var card = DSCardSheetState()
    /// Held past the binding going nil so the card keeps its content while it slides out.
    @State private var shownItem: Item?

    func body(content: Content) -> some View {
        if shouldUseCardSheet {
            content
                .fullScreenCover(isPresented: $card.coverBinding, onDismiss: onDismiss) {
                    DSCardSheetHost(isCardShown: $card.isCardShown, onBackgroundTap: { item = nil }) {
                        if let shownItem {
                            sheetContent(shownItem)
                        }
                    }
                }
                .onChange(of: item?.id, initial: true) { _, _ in
                    if let item {
                        shownItem = item
                    }
                    DSCardSheetState.update($card, presented: item != nil)
                }
                .onChange(of: card.phase) { _, phase in
                    if phase == .hidden {
                        item = nil
                    }
                }
        } else {
            content
                .sheet(item: $item, onDismiss: onDismiss) { item in
                    sheetContent(item)
                        .environment(\.routesToastsToPane, false)
                        .environment(\.askBeforeClosing, nil)
                }
        }
    }
}

/// The cover is presented and removed without the system slide (which would drag the dim along);
/// the card animates itself in on appear and out before the cover goes.
private struct DSCardSheetState {
    enum Phase {
        case hidden
        case covered
        case shown
    }

    var phase = Phase.hidden

    var isCardShown: Bool {
        get { phase == .shown }
        set { phase = newValue ? .shown : (phase == .hidden ? .hidden : .covered) }
    }

    @MainActor
    static func update(_ state: Binding<DSCardSheetState>, presented: Bool) {
        if presented {
            if state.wrappedValue.phase != .hidden {
                withAnimation(Constants.presentAnimation) { state.wrappedValue.phase = .shown }
            } else {
                withoutAnimation { state.wrappedValue.phase = .covered }
            }
        } else if state.wrappedValue.phase != .hidden {
            withAnimation(Constants.dismissAnimation) {
                state.wrappedValue.phase = .covered
            } completion: {
                guard state.wrappedValue.phase != .shown else { return }
                withoutAnimation { state.wrappedValue.phase = .hidden }
            }
        }
    }

    @MainActor
    private static func withoutAnimation(_ body: () -> Void) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction, body)
    }
}

private extension Binding where Value == DSCardSheetState {
    /// The cover's own binding. A view inside calling `dismiss()` removes the cover directly;
    /// the phase change tells the modifier to clear the caller's state.
    var coverBinding: Binding<Bool> {
        Binding<Bool>(
            get: { wrappedValue.phase != .hidden },
            set: { isPresented in
                if isPresented {
                    if wrappedValue.phase == .hidden {
                        wrappedValue.phase = .covered
                    }
                } else {
                    wrappedValue.phase = .hidden
                }
            }
        )
    }
}

private struct DSCardSheetHost<CardContent: View>: View {
    @Binding var isCardShown: Bool
    let onBackgroundTap: () -> Void
    @ViewBuilder let content: () -> CardContent
    @State private var keepsOpen = false

    var body: some View {
        ZStack(alignment: .bottom) {
            backdrop
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture(perform: closeFromOutside)
                .accessibilityHidden(true)

            if isCardShown {
                content()
                    .environment(\.isDSCardSheet, true)
                    .environment(\.askBeforeClosing, nil)
                    .frame(maxWidth: .sheetCardMaxWidth)
                    .clipShape(RoundedRectangle(cornerRadius: .radiusLarge, style: .continuous))
                    .padding(.space8)
                    .transition(.move(edge: .bottom))
            }
        }
        .accessibilityAction(.escape, closeFromOutside)
        .onPreferenceChange(DSKeepsSheetOpen.self) { [$keepsOpen] in $keepsOpen.wrappedValue = $0 }
        .presentationBackground(.clear)
        .onAppear {
            withAnimation(Constants.presentAnimation) { isCardShown = true }
        }
    }

    private func closeFromOutside() {
        if !keepsOpen {
            onBackgroundTap()
        }
    }

    /// The screen behind the card, frosted and dimmed; only dimmed with Reduce Transparency on.
    private var backdrop: some View {
        DSFrostedTint(
            Rectangle(),
            tint: .black,
            tintOpacity: Constants.dimOpacity,
            fallbackOpacity: Constants.dimOpacity
        )
        .opacity(isCardShown ? 1 : 0)
    }
}

#Preview("Card sheet") {
    @Previewable @State var isPresented = true
    Button("Show sheet") { isPresented = true }
        .dsSheet(isPresented: $isPresented) {
            Text(verbatim: "Sheet body")
                .padding(.space24)
        }
}
