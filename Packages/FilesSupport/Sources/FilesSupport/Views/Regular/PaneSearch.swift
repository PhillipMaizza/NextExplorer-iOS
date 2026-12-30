import DesignSystem
import Localization
import SwiftUI

public extension View {
    func paneSearch(
        _ text: Binding<String>?,
        prompt: String = L10n.Spotlight.placeholder,
        inspector: InspectorToggle? = nil
    ) -> some View {
        #if os(macOS)
            focusedSceneValue(\.topBarSearchText, text)
        #else
            modifier(PaneSearch(text: text, prompt: prompt, inspector: inspector))
        #endif
    }
}

#if os(iOS)
    private enum Metrics {
        static let maxWidth: CGFloat = 280
        static let minWidth: CGFloat = 180
        static let paneShare: CGFloat = 0.4
        static let roomyPaneWidth: CGFloat = 800
    }

    public struct CrowdedPaneSearchKey: PreferenceKey {
        public static let defaultValue = false

        public static func reduce(value: inout Bool, nextValue: () -> Bool) {
            value = value || nextValue()
        }
    }

    private struct PaneSearch: ViewModifier {
        let text: Binding<String>?
        let prompt: String
        let inspector: InspectorToggle?
        @Environment(\.isRegularLayout) private var isRegularLayout
        @State private var isExpanded = false
        @State private var paneWidth: CGFloat = .zero

        private var fieldWidth: CGFloat {
            min(Metrics.maxWidth, max(Metrics.minWidth, paneWidth * Metrics.paneShare))
        }

        private var isOpen: Bool {
            isExpanded || text?.wrappedValue.isEmpty == false
        }

        private func field(_ text: Binding<String>) -> some View {
            TopBarSearch(text: text, prompt: prompt, onDismiss: { setExpanded(false) }) {}
                .frame(width: fieldWidth)
        }

        private var button: some View {
            Button { setExpanded(true) } label: {
                Label { Text(L10n.Common.search) } icon: { IconKit.search }
            }
            .tint(Color.regularChromeText)
        }

        private func setExpanded(_ expanded: Bool) {
            withAnimation(DSMotion.listDiff) { isExpanded = expanded }
        }

        func body(content: Content) -> some View {
            content
                .onGeometryChange(for: CGFloat.self, of: \.size.width) { paneWidth = $0 }
                .preference(key: CrowdedPaneSearchKey.self, value: isOpen && paneWidth < Metrics.roomyPaneWidth)
                .toolbar {
                    if isRegularLayout {
                        if let text {
                            if isOpen {
                                if #available(iOS 26.0, *) {
                                    ToolbarSpacer(.fixed, placement: .topBarTrailing)
                                    ToolbarItem(placement: .topBarTrailing) { field(text) }
                                        .sharedBackgroundVisibility(.hidden)
                                } else {
                                    ToolbarItem(placement: .topBarTrailing) { field(text) }
                                }
                            } else {
                                PadToolbarSpacer()
                                ToolbarItem(placement: .topBarTrailing) { button }
                            }
                        }
                        if let inspector {
                            PadInspectorToolbar(toggle: inspector)
                        }
                    }
                }
        }
    }
#endif
