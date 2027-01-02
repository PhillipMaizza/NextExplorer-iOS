#if os(macOS)
    import AppKit
    @testable import DesignSystem
    import SwiftUI
    import Testing

    @Suite("Where a right click menu opens")
    @MainActor
    struct MacContextMenuPlacementTests {
        private static let screen = NSRect(x: 0, y: 0, width: 1_000, height: 600)
        private static let size = NSSize(width: 200, height: 400)

        struct Case: CustomTestStringConvertible {
            let testDescription: String
            let anchor: NSPoint
            var flipX: CGFloat = 300
            var direction: LayoutDirection?
            let origin: NSPoint
        }

        @Test("The menu stays on the screen and a submenu opens on the side its arrow points to", arguments: [
            Case(testDescription: "room below", anchor: NSPoint(x: 100, y: 500), origin: NSPoint(x: 100, y: 100)),
            Case(testDescription: "room above only", anchor: NSPoint(x: 100, y: 150), origin: NSPoint(x: 100, y: 150)),
            Case(
                testDescription: "no room either way",
                anchor: NSPoint(x: 100, y: 300),
                origin: NSPoint(x: 100, y: 200)
            ),
            Case(
                testDescription: "submenu",
                anchor: NSPoint(x: 500, y: 500),
                direction: .leftToRight,
                origin: NSPoint(x: 500, y: 100)
            ),
            Case(
                testDescription: "submenu at the right edge",
                anchor: NSPoint(x: 900, y: 500),
                direction: .leftToRight,
                origin: NSPoint(x: 100, y: 100)
            ),
            Case(
                testDescription: "submenu, right to left",
                anchor: NSPoint(x: 500, y: 500),
                direction: .rightToLeft,
                origin: NSPoint(x: 100, y: 100)
            ),
            Case(
                testDescription: "submenu, right to left, at the left edge",
                anchor: NSPoint(x: 500, y: 500),
                flipX: 150,
                direction: .rightToLeft,
                origin: NSPoint(x: 500, y: 100)
            ),
        ])
        func opensOnScreen(_ testCase: Case) {
            #expect(MacContextMenuPresenter.origin(
                of: Self.size,
                anchor: testCase.anchor,
                flipX: testCase.flipX,
                in: Self.screen,
                direction: testCase.direction
            ) == testCase.origin)
        }
    }
#endif
