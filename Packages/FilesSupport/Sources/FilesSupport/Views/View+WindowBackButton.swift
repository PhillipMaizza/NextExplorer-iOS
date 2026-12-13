import SwiftUI

public extension View {
    func hidesSystemBackOnMac() -> some View {
        #if os(macOS)
            navigationBarBackButtonHidden()
        #else
            self
        #endif
    }
}

public extension View {
    func instantPushOnMac(depth: Int) -> some View {
        #if os(macOS)
            transaction(value: depth) { $0.disablesAnimations = true }
                .environment(\.stackDepth, depth)
        #else
            environment(\.stackDepth, depth)
        #endif
    }
}

extension EnvironmentValues {
    @Entry var stackDepth = 0
}

#if os(macOS)

    private struct FocusWhenOnTop: ViewModifier {
        let isFocused: FocusState<Bool>.Binding

        @Environment(\.stackDepth) private var stackDepth
        @State private var ownDepth: Int?

        func body(content: Content) -> some View {
            content
                .onAppear {
                    ownDepth = ownDepth ?? stackDepth
                    focus()
                }
                .onChange(of: stackDepth) { _, depth in
                    guard depth == ownDepth else { return }
                    focus()
                }
        }

        private func focus() {
            Task { isFocused.wrappedValue = true }
        }
    }

    public extension View {
        func focusedWhenOnTop(_ isFocused: FocusState<Bool>.Binding) -> some View {
            focused(isFocused)
                .focusEffectDisabled()
                .modifier(FocusWhenOnTop(isFocused: isFocused))
        }
    }
#else
    public extension View {
        func focusedWhenOnTop(_ isFocused: FocusState<Bool>.Binding) -> some View {
            focused(isFocused)
                .focusEffectDisabled()
        }
    }
#endif
