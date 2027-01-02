import Localization
import SwiftUI

@MainActor
public final class TextFinder {
    private var show: (() -> Void)?

    public init() {}

    public func attach(_ show: @escaping () -> Void) {
        self.show = show
    }

    public func callAsFunction() {
        show?()
    }
}

public extension EnvironmentValues {
    @Entry var textFinder: TextFinder?
    @Entry var canFindInText = true
}

public extension FocusedValues {
    @Entry var textFinder: TextFinder?
}

extension TextFinder: Equatable {
    public nonisolated static func == (lhs: TextFinder, rhs: TextFinder) -> Bool {
        lhs === rhs
    }
}

public extension View {
    func findsInText() -> some View {
        modifier(TextFind())
    }

    func onTextFinderChange(_ finder: Binding<TextFinder?>) -> some View {
        onPreferenceChange(TextFinderKey.self) { found in
            finder.wrappedValue = found
        }
    }
}

private struct TextFinderKey: PreferenceKey {
    static var defaultValue: TextFinder? {
        nil
    }

    static func reduce(value: inout TextFinder?, nextValue: () -> TextFinder?) {
        value = value ?? nextValue()
    }
}

#if os(iOS)
    public struct FindToolbarItem: ToolbarContent {
        let finder: TextFinder?

        public init(finder: TextFinder?) {
            self.finder = finder
        }

        public var body: some ToolbarContent {
            if let finder {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { finder() } label: { IconKit.search.foregroundStyle(Color.primaryDS) }
                        .accessibilityLabelWithTooltip(L10n.Common.search)
                }
            }
        }
    }
#endif

private struct TextFind: ViewModifier {
    @State private var finder = TextFinder()
    @Environment(\.canFindInText) private var canFind

    func body(content: Content) -> some View {
        content
            .environment(\.textFinder, canFind ? finder : nil)
            .focusedSceneValue(\.textFinder, canFind ? finder : nil)
            .preference(key: TextFinderKey.self, value: canFind ? finder : nil)
    }
}
