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
        static let fontStep: CGFloat = 0.25
    }

    struct MacTableFlatHeader: NSViewRepresentable {
        func makeNSView(context _: Context) -> NSView {
            TableFinder()
        }

        func updateNSView(_: NSView, context _: Context) {}

        nonisolated static func titleFrame(
            for size: NSSize,
            in frame: NSRect,
            hasArrow: Bool,
            isMirrored: Bool
        ) -> NSRect {
            let width = min(size.width.rounded(.up), titleRoom(in: frame, hasArrow: hasArrow))
            let x = isMirrored ? frame.maxX - Metrics.titleInset - width : frame.minX + Metrics.titleInset
            return NSRect(x: x, y: frame.midY - size.height / 2, width: width, height: size.height)
        }

        nonisolated static func fitted(
            _ title: NSAttributedString,
            in frame: NSRect,
            hasArrow: Bool
        ) -> NSAttributedString {
            guard title.length > 0,
                  let font = title.attribute(.font, at: 0, effectiveRange: nil) as? NSFont
            else { return title }
            let room = titleRoom(in: frame, hasArrow: hasArrow)
            let smallest = font.pointSize * RegularTableMetrics.textMinimumScale
            let fitted = NSMutableAttributedString(attributedString: title)
            for size in stride(from: font.pointSize, through: smallest, by: -Metrics.fontStep)
                where fitted.size().width > room
            {
                fitted.addAttribute(
                    .font,
                    value: font.withSize(size),
                    range: NSRange(location: 0, length: title.length)
                )
            }
            return fitted
        }

        private nonisolated static func titleRoom(in frame: NSRect, hasArrow: Bool) -> CGFloat {
            let arrowRoom = hasArrow ? Metrics.arrowTrailing + Metrics.arrowSize : 0
            return max(frame.width - 2 * Metrics.titleInset - arrowRoom, 0)
        }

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
            private var isMirrored: Bool { tableView?.userInterfaceLayoutDirection == .rightToLeft }

            private func drawTitle(_ text: NSAttributedString, in frame: NSRect, hasArrow: Bool) {
                let title = MacTableFlatHeader.fitted(text, in: frame, hasArrow: hasArrow)
                title.draw(
                    with: MacTableFlatHeader.titleFrame(
                        for: title.size(), in: frame, hasArrow: hasArrow, isMirrored: isMirrored
                    ),
                    options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine]
                )
            }

            private func drawArrow(ascending: Bool, in frame: NSRect) {
                let symbol = ascending ? Metrics.ascendingSymbol : Metrics.descendingSymbol
                let configuration = NSImage.SymbolConfiguration(pointSize: Metrics.arrowSize, weight: .semibold)
                    .applying(.init(paletteColors: [.secondaryLabelColor]))
                guard let arrow = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
                    .withSymbolConfiguration(configuration) else { return }
                let origin = NSPoint(
                    x: isMirrored
                        ? frame.minX + Metrics.arrowTrailing
                        : frame.maxX - Metrics.arrowTrailing - arrow.size.width,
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
                    let isSorted = sort?.key != nil && sort?.key == column.sortDescriptorPrototype?.key
                    drawTitle(column.headerCell.attributedStringValue, in: frame, hasArrow: isSorted)
                    if let sort, isSorted {
                        drawArrow(ascending: sort.ascending, in: frame)
                    }
                    if index > 0 {
                        NSColor.separatorColor.setFill()
                        let edge = isMirrored ? frame.maxX - 1 : frame.minX
                        NSRect(x: edge, y: frame.minY + 6, width: 1, height: frame.height - 12).fill()
                    }
                }
            }
        }
    }
#endif
