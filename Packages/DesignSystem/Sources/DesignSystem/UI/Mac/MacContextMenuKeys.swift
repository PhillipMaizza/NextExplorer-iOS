#if os(macOS)
    import SwiftUI

    extension EnvironmentValues {
        @Entry var regularMenuShortcut: KeyboardShortcut?
    }

    extension EnvironmentValues {
        @Entry var macContextMenuRowIndex: Int?
    }

    public extension View {
        func regularMenuShortcut(_ shortcut: KeyboardShortcut) -> some View {
            keyboardShortcut(shortcut).environment(\.regularMenuShortcut, shortcut)
        }
    }

    extension KeyboardShortcut {
        private static let forwardedDelete: Character = "\u{7F}"

        init?(characters: String?, flags: NSEvent.ModifierFlags) {
            guard let typed = characters?.lowercased().first else { return nil }
            var modifiers: EventModifiers = []
            if flags.contains(.command) { modifiers.insert(.command) }
            if flags.contains(.shift) { modifiers.insert(.shift) }
            if flags.contains(.option) { modifiers.insert(.option) }
            if flags.contains(.control) { modifiers.insert(.control) }
            guard !modifiers.isEmpty else { return nil }
            self.init(typed == Self.forwardedDelete ? .delete : KeyEquivalent(typed), modifiers: modifiers)
        }
    }

    @MainActor
    @Observable
    final class MacContextMenuKeys {
        private struct Row {
            let isSubmenu: Bool
            let shortcut: KeyboardShortcut?
            let action: () -> Void
        }

        private(set) var highlighted: Int?
        @ObservationIgnored private var rows: [Int: Row] = [:]
        @ObservationIgnored private var highlightsFirstRow = false

        var isSubmenuHighlighted: Bool {
            highlighted.flatMap { rows[$0] }?.isSubmenu ?? false
        }

        func register(
            _ index: Int,
            isEnabled: Bool,
            isSubmenu: Bool = false,
            shortcut: KeyboardShortcut? = nil,
            action: @escaping () -> Void
        ) {
            rows[index] = isEnabled ? Row(isSubmenu: isSubmenu, shortcut: shortcut, action: action) : nil
            if highlightsFirstRow {
                highlighted = rows.keys.min()
            }
        }

        func unregister(_ index: Int) {
            rows[index] = nil
        }

        func hover(_ index: Int, isOver: Bool) {
            highlightsFirstRow = false
            if isOver {
                highlighted = index
            } else if highlighted == index, rows[index]?.isSubmenu != true {
                highlighted = nil
            }
        }

        func highlightFirstRow() {
            highlightsFirstRow = true
            highlighted = rows.keys.min()
        }

        func move(by step: Int) {
            highlightsFirstRow = false
            let order = rows.keys.sorted()
            guard let current = highlighted else {
                highlighted = step > 0 ? order.first : order.last
                return
            }
            highlighted = step > 0
                ? order.first { $0 > current } ?? order.first
                : order.last { $0 < current } ?? order.last
        }

        func activate() {
            highlighted.flatMap { rows[$0] }?.action()
        }

        func activate(_ pressed: KeyboardShortcut) {
            rows.values.first { $0.shortcut == pressed }?.action()
        }
    }
#endif
