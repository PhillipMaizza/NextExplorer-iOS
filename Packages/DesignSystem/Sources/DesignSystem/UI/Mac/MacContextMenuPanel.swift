#if os(macOS)
    import AppKit
    import CoreModels
    import SwiftUI

    private typealias Metrics = ActionMenuMetrics

    extension EnvironmentValues {
        @Entry var macContextMenuDepth: Int?
    }

    @MainActor
    public final class MacContextMenuPresenter {
        public static let shared = MacContextMenuPresenter()

        private struct Level {
            let panel: NSPanel
            let anchor: NSPoint
            let flipX: CGFloat
            let keys: MacContextMenuKeys
            let submenuDirection: LayoutDirection
        }

        private var levels: [Level] = []
        private weak var window: NSWindow?
        private var anchor: NSPoint?
        private var picker: NSSharingServicePicker?
        private var onClose: (() -> Void)?
        private var openedAt: TimeInterval = 0
        private var monitors: [Any] = []
        private var observers: [NSObjectProtocol] = []

        public func show(
            _ content: some View,
            environment: EnvironmentValues,
            at point: NSPoint,
            in window: NSWindow,
            onClose: @escaping () -> Void = {}
        ) {
            close()
            self.window = window
            self.onClose = onClose
            anchor = point
            openedAt = ProcessInfo.processInfo.systemUptime
            guard present(content, environment: environment, anchor: point, flipX: point.x) else {
                close()
                return
            }
            watch()
        }

        func showSubmenu(_ content: some View, environment: EnvironmentValues, depth: Int, rowFrame: CGRect) {
            closeSubmenus(from: depth)
            guard depth > 0, depth == levels.count, let parent = levels.last?.panel else { return }
            let anchor = NSPoint(
                x: parent.frame.minX + rowFrame.maxX + Metrics.padding,
                y: parent.frame.maxY - rowFrame.minY + Metrics.padding
            )
            _ = present(
                content,
                environment: environment,
                anchor: anchor,
                flipX: parent.frame.minX + rowFrame.minX - Metrics.padding
            )
        }

        func share(_ items: [Any]) {
            guard let window, let view = window.contentView, let anchor else { return }
            let point = view.convert(window.convertPoint(fromScreen: anchor), from: nil)
            let picker = NSSharingServicePicker(items: items)
            self.picker = picker
            picker.show(relativeTo: NSRect(origin: point, size: .zero), of: view, preferredEdge: .maxY)
        }

        func closeSubmenus(from depth: Int) {
            while levels.count > max(depth, 1) {
                levels.removeLast().panel.close()
            }
        }

        func close() {
            monitors.forEach(NSEvent.removeMonitor)
            monitors = []
            observers.forEach(NotificationCenter.default.removeObserver)
            observers = []
            levels.forEach { $0.panel.close() }
            levels = []
            let onClose = onClose
            self.onClose = nil
            onClose?()
        }

        private func present(
            _ content: some View,
            environment: EnvironmentValues,
            anchor: NSPoint,
            flipX: CGFloat
        ) -> Bool {
            let keys = MacContextMenuKeys()
            let host = MacContextMenuHost(rootView: AnyView(content.environment(keys).environment(\.self, environment)))
            guard host.fittingSize.height > Metrics.padding * 2 + 1 else { return false }
            let panel = MacContextMenuWindow(
                contentRect: NSRect(origin: anchor, size: host.fittingSize),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.identifier = NSUserInterfaceItemIdentifier(AccessibilityIdentifiers.ContextMenu.panel)
            panel.isReleasedWhenClosed = false
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = true
            panel.level = .popUpMenu
            panel.appearance = window?.effectiveAppearance
            panel.contentView = host
            let level = Level(
                panel: panel,
                anchor: anchor,
                flipX: flipX,
                keys: keys,
                submenuDirection: environment.layoutDirection
            )
            levels.append(level)
            host.onResize = { [weak self, weak panel] in
                guard let self, let level = levels.first(where: { $0.panel === panel }) else { return }
                place(level)
            }
            place(level)
            panel.orderFront(nil)
            DispatchQueue.main.async { [weak self] in self?.place(level) }
            return true
        }

        private func place(_ level: Level) {
            let size = level.panel.contentView?.fittingSize ?? .zero
            let bounds = window?.screen?.visibleFrame ?? .infinite
            let isSubmenu = level.panel !== levels.first?.panel
            let origin = Self.origin(
                of: size,
                anchor: level.anchor,
                flipX: level.flipX,
                in: bounds,
                direction: isSubmenu ? level.submenuDirection : nil
            )
            level.panel.setFrame(NSRect(origin: origin, size: size), display: true)
        }

        static func origin(
            of size: NSSize,
            anchor: NSPoint,
            flipX: CGFloat,
            in bounds: NSRect,
            direction: LayoutDirection?
        ) -> NSPoint {
            var origin = NSPoint(x: anchor.x, y: anchor.y - size.height)
            if origin.y < bounds.minY {
                origin.y = direction == nil ? max(bounds.minY, min(anchor.y, bounds.maxY - size.height)) : bounds.minY
            }
            let before = flipX - size.width
            if direction == .rightToLeft ? before >= bounds.minX : origin.x + size.width > bounds.maxX {
                origin.x = before
            }
            return origin
        }

        private func isPanel(_ windowNumber: Int) -> Bool {
            levels.contains { $0.panel.windowNumber == windowNumber }
        }

        private static func isDismissing(_ event: NSEvent) -> Bool {
            guard event.type == .scrollWheel else { return true }
            let isTouchNoise = event.phase.contains(.mayBegin) || event.phase.contains(.began)
                || event.phase.contains(.cancelled)
            return !isTouchNoise && max(abs(event.scrollingDeltaX), abs(event.scrollingDeltaY)) > 0
        }

        private func watch() {
            let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel]
            if let local = NSEvent.addLocalMonitorForEvents(
                matching: clicks.union(.keyDown),
                handler: { [weak self] event in
                    let windowNumber = event.windowNumber
                    let timestamp = event.timestamp
                    if event.type == .keyDown {
                        let keyCode = event.keyCode
                        let shortcut = KeyboardShortcut(
                            characters: event.charactersIgnoringModifiers, flags: event.modifierFlags
                        )
                        let isConsumed = MainActor.assumeIsolated { self?.consumeKey(keyCode, shortcut) ?? false }
                        return isConsumed ? nil : event
                    }
                    guard Self.isDismissing(event) else { return event }
                    MainActor.assumeIsolated {
                        guard let self, timestamp > self.openedAt, !self.isPanel(windowNumber) else { return }
                        self.close()
                    }
                    return event
                }
            ) {
                monitors.append(local)
            }
            if let global = NSEvent.addGlobalMonitorForEvents(matching: clicks, handler: { [weak self] event in
                guard Self.isDismissing(event) else { return }
                let timestamp = event.timestamp
                MainActor.assumeIsolated {
                    guard let self, timestamp > self.openedAt else { return }
                    self.close()
                }
            }) {
                monitors.append(global)
            }
            let center = NotificationCenter.default
            for name in [NSApplication.didResignActiveNotification, NSMenu.didEndTrackingNotification] {
                observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.close() }
                })
            }
        }

        private func consumeKey(_ keyCode: UInt16, _ shortcut: KeyboardShortcut?) -> Bool {
            guard !levels.isEmpty else { return false }
            guard let key = Key(rawValue: keyCode) else {
                if let shortcut {
                    levels.forEach { $0.keys.activate(shortcut) }
                }
                return true
            }
            let active = levels.lastIndex { $0.keys.highlighted != nil } ?? 0
            let keys = levels[active].keys
            let isMirrored = levels[active].submenuDirection == .rightToLeft
            switch key {
            case .escape:
                close()
            case .down:
                keys.move(by: 1)
            case .up:
                keys.move(by: -1)
            case isMirrored ? .right : .left:
                closeSubmenus(from: active)
            default:
                let opensSubmenu = keys.isSubmenuHighlighted
                guard opensSubmenu || (key != .right && key != .left) else { break }
                keys.activate()
                if opensSubmenu, levels.indices.contains(active + 1) {
                    levels[active + 1].keys.highlightFirstRow()
                }
            }
            return true
        }

        private enum Key: UInt16 {
            case escape = 53
            case down = 125
            case up = 126
            case left = 123
            case right = 124
            case `return` = 36
            case enter = 76
            case space = 49
        }
    }

    private final class MacContextMenuWindow: NSPanel {
        override var canBecomeKey: Bool {
            true
        }
    }

    private final class MacContextMenuHost: NSHostingView<AnyView> {
        var onResize: (() -> Void)?

        override func acceptsFirstMouse(for _: NSEvent?) -> Bool {
            true
        }

        override func invalidateIntrinsicContentSize() {
            super.invalidateIntrinsicContentSize()
            DispatchQueue.main.async { [weak self] in self?.onResize?() }
        }
    }

#endif
