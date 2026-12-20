#if os(macOS)
    import AppKit
    import DesignSystem
    import SwiftUI

    private enum Metrics {
        static let titleInset: CGFloat = .space8
        static let arrowSize: CGFloat = 9
        static let arrowTrailing: CGFloat = 10
    }

    struct MacTableFlatHeader: NSViewRepresentable {
        func makeNSView(context _: Context) -> NSView {
            NSView()
        }

        func makeCoordinator() -> Coordinator {
            Coordinator()
        }

        func updateNSView(_ view: NSView, context: Context) {
            guard context.coordinator.observation == nil else { return }
            DispatchQueue.main.async {
                guard context.coordinator.observation == nil,
                      let table = MacTableRowScroller.table(near: view) else { return }
                context.coordinator.observation = table.observe(\.headerView, options: [.initial, .new]) { table, _ in
                    MainActor.assumeIsolated {
                        guard let current = table.headerView, !(current is FlatHeaderView) else { return }
                        table.headerView = FlatHeaderView(frame: current.frame)
                    }
                }
            }
        }

        final class Coordinator {
            var observation: NSKeyValueObservation?
        }

        private final class FlatHeaderView: NSTableHeaderView {
            override func viewDidMoveToWindow() {
                super.viewDidMoveToWindow()
                paintCard()
            }

            override func viewDidChangeEffectiveAppearance() {
                super.viewDidChangeEffectiveAppearance()
                paintCard()
            }

            private func paintCard() {
                wantsLayer = true
                effectiveAppearance.performAsCurrentDrawingAppearance {
                    layer?.backgroundColor = NSColor(Color.regularCard).cgColor
                }
            }

            private func drawArrow(ascending: Bool, in frame: NSRect) {
                let symbol = ascending ? "chevron.up" : "chevron.down"
                let configuration = NSImage.SymbolConfiguration(pointSize: Metrics.arrowSize, weight: .semibold)
                    .applying(.init(paletteColors: [.secondaryLabelColor]))
                guard let arrow = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
                    .withSymbolConfiguration(configuration) else { return }
                let origin = NSPoint(
                    x: frame.maxX - Metrics.arrowTrailing - arrow.size.width,
                    y: frame.midY - arrow.size.height / 2
                )
                arrow.draw(
                    in: NSRect(origin: origin, size: arrow.size),
                    from: .zero,
                    operation: .sourceOver,
                    fraction: 1,
                    respectFlipped: true,
                    hints: nil
                )
            }

            override func draw(_: NSRect) {
                guard let table = tableView else { return }
                NSColor.separatorColor.setFill()
                NSRect(x: 0, y: bounds.height - 1, width: bounds.width, height: 1).fill()
                let sort = table.sortDescriptors.first
                for (index, column) in table.tableColumns.enumerated() {
                    let frame = headerRect(ofColumn: index)
                    let title = column.headerCell.attributedStringValue
                    title.draw(at: NSPoint(x: frame.minX + Metrics.titleInset, y: frame.midY - title.size().height / 2))
                    if let sort, let key = sort.key, key == column.sortDescriptorPrototype?.key {
                        drawArrow(ascending: sort.ascending, in: frame)
                    }
                    if index > 0 {
                        NSColor.separatorColor.setFill()
                        NSRect(x: frame.minX, y: frame.minY + 6, width: 1, height: frame.height - 12).fill()
                    }
                }
            }
        }
    }
#endif
