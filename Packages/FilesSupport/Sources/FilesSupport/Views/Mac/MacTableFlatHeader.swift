#if os(macOS)
    import AppKit
    import DesignSystem
    import SwiftUI

    private enum Metrics {
        static let ascendingSymbol = "chevron.up"
        static let descendingSymbol = "chevron.down"
        static let titleInset: CGFloat = .space8
        static let arrowSize: CGFloat = 9
        static let arrowTrailing: CGFloat = 10
    }

    struct MacTableFlatHeader: NSViewRepresentable {
        func makeNSView(context _: Context) -> NSView {
            TableFinder()
        }

        func updateNSView(_: NSView, context _: Context) {}

        private final class TableFinder: NSView {
            private weak var table: NSTableView?
            private var observation: NSKeyValueObservation?

            override func viewDidMoveToWindow() {
                super.viewDidMoveToWindow()
                findTable()
            }

            override func viewDidUnhide() {
                super.viewDidUnhide()
                findTable()
            }

            override func setFrameSize(_ newSize: NSSize) {
                super.setFrameSize(newSize)
                findTable()
            }

            private static func hasSystemHeader(_ table: NSTableView) -> Bool {
                table.headerView.map { !($0 is FlatHeaderView) } ?? false
            }

            private func findTable() {
                DispatchQueue.main.async { [weak self] in
                    guard let self, window != nil, table?.window == nil,
                          let found = MacTableRowScroller.table(near: self, where: Self.hasSystemHeader)
                    else { return }
                    table = found
                    observation = found.observe(\.headerView, options: [.initial, .new]) { table, _ in
                        MainActor.assumeIsolated {
                            guard let current = table.headerView, !(current is FlatHeaderView) else { return }
                            table.headerView = FlatHeaderView(frame: current.frame)
                        }
                    }
                }
            }
        }

        private final class FlatHeaderView: NSTableHeaderView {
            private func drawArrow(ascending: Bool, in frame: NSRect) {
                let symbol = ascending ? Metrics.ascendingSymbol : Metrics.descendingSymbol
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
                NSColor(Color.regularCard).setFill()
                bounds.fill()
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
