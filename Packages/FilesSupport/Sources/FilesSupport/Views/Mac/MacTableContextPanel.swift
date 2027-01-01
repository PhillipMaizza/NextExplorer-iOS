#if os(macOS)
    import AppKit
    import DesignSystem
    import SwiftUI

    private enum Metrics {
        static let ringWidth: CGFloat = .space2
    }

    struct MacTableContextPanel<ID: Hashable, Menu: View>: ViewModifier {
        let selection: Set<ID>
        var ignoredIDs: Set<ID> = []
        @ViewBuilder let menu: (Set<ID>) -> Menu
        @Environment(\.accessibilityEnabled) private var isAccessibilityEnabled
        @Environment(\.isEnabled) private var isEnabled

        func body(content: Content) -> some View {
            content
                .background {
                    MacTableRightClickCatcher(isAccessibilityEnabled: isAccessibilityEnabled) { click in
                        guard isEnabled else { return }
                        let ids: Set<ID>
                        if let row = click.row {
                            guard let id = row as? ID, !ignoredIDs.contains(id) else { return }
                            ids = selection.contains(id) ? selection : [id]
                        } else {
                            ids = []
                        }
                        MacContextMenuPresenter.shared.show(
                            MacContextMenuPanel { menu(ids) },
                            environment: click.environment,
                            at: click.point,
                            in: click.window,
                            onClose: click.onClose
                        )
                    }
                }
        }
    }

    public extension View {
        func macTableContextPanel<ID: Hashable>(
            selection: Set<ID>,
            ignoredIDs: Set<ID> = [],
            @ViewBuilder menu: @escaping (Set<ID>) -> some View
        ) -> some View {
            modifier(MacTableContextPanel(selection: selection, ignoredIDs: ignoredIDs, menu: menu))
        }
    }

    private struct RightClick {
        let row: AnyHashable?
        let point: NSPoint
        let window: NSWindow
        let environment: EnvironmentValues
        let onClose: () -> Void
    }

    private struct MacTableRightClickCatcher: NSViewRepresentable {
        let isAccessibilityEnabled: Bool
        let onRightClick: (RightClick) -> Void

        func makeNSView(context: Context) -> NSView {
            let view = NSView()
            context.coordinator.environment = context.environment
            context.coordinator.install(on: view)
            return view
        }

        func updateNSView(_: NSView, context: Context) {
            context.coordinator.onRightClick = onRightClick
            context.coordinator.environment = context.environment
        }

        static func dismantleNSView(_: NSView, coordinator: Coordinator) {
            coordinator.uninstall()
        }

        func makeCoordinator() -> Coordinator {
            Coordinator(onRightClick: onRightClick)
        }

        @MainActor
        final class Coordinator {
            var onRightClick: (RightClick) -> Void
            var environment = EnvironmentValues()
            private weak var view: NSView?
            private static let catchers = NSHashTable<Coordinator>.weakObjects()
            private static var monitor: Any?

            init(onRightClick: @escaping (RightClick) -> Void) {
                self.onRightClick = onRightClick
            }

            func install(on view: NSView) {
                self.view = view
                Self.catchers.add(self)
                guard Self.monitor == nil else { return }
                Self.monitor = NSEvent.addLocalMonitorForEvents(matching: [.rightMouseDown, .leftMouseDown]) { event in
                    let isSecondary = event.type == .rightMouseDown
                        || event.modifierFlags.intersection(.deviceIndependentFlagsMask).contains(.control)
                    guard isSecondary else { return event }
                    let location = event.locationInWindow
                    let windowNumber = event.windowNumber
                    let isConsumed = MainActor.assumeIsolated {
                        Self.dispatch(location: location, windowNumber: windowNumber)
                    }
                    return isConsumed ? nil : event
                }
            }

            func uninstall() {
                Self.catchers.remove(self)
                if Self.catchers.count == 0, let monitor = Self.monitor {
                    NSEvent.removeMonitor(monitor)
                    Self.monitor = nil
                }
            }

            private static func dispatch(location: NSPoint, windowNumber: Int) -> Bool {
                guard let window = NSApp.window(withWindowNumber: windowNumber),
                      let hit = window.contentView?.superview?.hitTest(location)
                else { return false }
                for catcher in catchers.allObjects {
                    guard let view = catcher.view, view.window === window, !view.isHiddenOrHasHiddenAncestor,
                          let table = MacTableRowScroller.table(near: view), hit.isDescendant(of: table)
                    else { continue }
                    catcher.handle(location: location, in: window, table: table)
                    return true
                }
                return false
            }

            private static func highlight(on rowView: NSTableRowView) -> CALayer {
                rowView.wantsLayer = true
                let ring = CALayer()
                let cells = rowView.subviews.map(\.frame).reduce(CGRect.null) { $0.union($1) }
                let span = cells.isNull ? rowView.bounds : cells
                ring.frame = CGRect(
                    x: span.minX,
                    y: rowView.bounds.minY,
                    width: span.width,
                    height: rowView.bounds.height
                )
                .insetBy(dx: Metrics.ringWidth / 2, dy: Metrics.ringWidth / 2)
                ring.cornerRadius = .radiusSmall
                ring.borderWidth = Metrics.ringWidth
                rowView.effectiveAppearance.performAsCurrentDrawingAppearance {
                    ring.borderColor = NSColor.selectedContentBackgroundColor.cgColor
                }
                rowView.layer?.addSublayer(ring)
                return ring
            }

            private func handle(location: NSPoint, in window: NSWindow, table: NSTableView) {
                let row = table.row(at: table.convert(location, from: nil))
                let rowView = row >= 0 ? table.rowView(atRow: row, makeIfNecessary: false) : nil
                let tag = rowView.flatMap(MacRowTagView.first(in:))
                guard rowView == nil || tag != nil else { return }
                let highlight = rowView.flatMap { $0.isSelected ? nil : Self.highlight(on: $0) }
                onRightClick(RightClick(
                    row: tag?.id,
                    point: window.convertPoint(toScreen: location),
                    window: window,
                    environment: environment
                ) {
                    highlight?.removeFromSuperlayer()
                })
            }
        }
    }

    final class MacRowTagView: NSView {
        var id: AnyHashable?

        override func hitTest(_: NSPoint) -> NSView? {
            nil
        }

        static func first(in view: NSView) -> MacRowTagView? {
            if let tag = view as? MacRowTagView {
                return tag
            }
            return view.subviews.lazy.compactMap(first(in:)).first
        }
    }

    private struct MacRowTag: NSViewRepresentable {
        let id: AnyHashable

        func makeNSView(context _: Context) -> MacRowTagView {
            MacRowTagView()
        }

        func updateNSView(_ view: MacRowTagView, context _: Context) {
            view.id = id
        }
    }

    public extension View {
        func rowTag(_ id: some Hashable) -> some View {
            background(MacRowTag(id: AnyHashable(id)))
        }
    }
#endif
