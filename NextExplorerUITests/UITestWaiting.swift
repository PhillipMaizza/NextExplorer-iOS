import CoreModels
import Localization
import XCTest

enum UITestTimeout {
    static let standard: TimeInterval = 10
    static let short: TimeInterval = 3
    static let pollInterval: TimeInterval = 0.25
    static let tabTapAttempts = 3
    static let dragPress: TimeInterval = 0.05
    static let revealSwipes = 4
    static let menuDragShare: CGFloat = 0.6
    static let menuWidthShare: CGFloat = 0.8
}

@MainActor
func savedCopyNote(in app: XCUIApplication) -> XCUIElement {
    let fixedPart = L10n.Browse.offlineBannerDetail("").trimmingCharacters(in: .whitespaces)
    return app.staticTexts
        .matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", fixedPart, fixedPart))
        .firstMatch
}

@MainActor
func waitUntil(_ predicate: NSPredicate, on object: Any, timeout: TimeInterval = UITestTimeout.standard) -> Bool {
    XCTWaiter()
        .wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: object)], timeout: timeout) == .completed
}

@MainActor
extension XCUIElement {
    @discardableResult
    func waitToAppear(
        _ timeout: TimeInterval = UITestTimeout.standard,
        _ message: String = "",
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> Bool {
        let appeared = waitForExistence(timeout: timeout)
        XCTAssertTrue(appeared, message.isEmpty ? "Expected \(self) to appear" : message, file: file, line: line)
        return appeared
    }

    func appears(within timeout: TimeInterval = UITestTimeout.short) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if exists {
                return true
            }
            RunLoop.current.run(until: Date().addingTimeInterval(UITestTimeout.pollInterval))
        }
        return exists
    }

    @discardableResult
    func waitToVanish(_ timeout: TimeInterval = UITestTimeout.standard) -> Bool {
        waitUntil(NSPredicate(format: "exists == false"), on: self, timeout: timeout)
    }

    func isFocused(within timeout: TimeInterval = UITestTimeout.standard) -> Bool {
        waitUntil(NSPredicate(format: "hasKeyboardFocus == true"), on: self, timeout: timeout)
    }

    func isEnabled(within timeout: TimeInterval = UITestTimeout.standard) -> Bool {
        waitUntil(NSPredicate(format: "isEnabled == true"), on: self, timeout: timeout)
    }

    @discardableResult
    func waitForFrameToSettle(_ timeout: TimeInterval = UITestTimeout.standard) -> Bool {
        var lastFrame = CGRect.null
        let settled = NSPredicate { object, _ in
            guard let element = object as? XCUIElement, element.exists, element.isHittable else {
                lastFrame = .null
                return false
            }
            defer { lastFrame = element.frame }
            return element.frame == lastFrame
        }
        return waitUntil(settled, on: self, timeout: timeout)
    }

    @discardableResult
    func waitToBeHittable(
        _ timeout: TimeInterval = UITestTimeout.standard,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> Bool {
        let ok = waitUntil(NSPredicate(format: "isHittable == true"), on: self, timeout: timeout)
        XCTAssertTrue(ok, "Expected \(self) to be hittable", file: file, line: line)
        return ok
    }

    func longPress(_ duration: TimeInterval = 1.1) {
        press(forDuration: duration)
    }

    func clearAndType(_ text: String) {
        tap()
        coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        if let existing = value as? String, !existing.isEmpty {
            let deletes = String(repeating: XCUIKeyboardKey.delete.rawValue, count: existing.count)
            typeText(deletes)
        }
        guard !text.isEmpty else { return }
        #if os(macOS)
            paste(text)
        #else
            typeText(text)
        #endif
    }
}

#if os(macOS)
    import AppKit

    extension XCUIElement {
        func tap() {
            click()
        }

        func paste(_ text: String) {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            typeKey(MacUITestCase.Constants.pasteKey, modifierFlags: .command)
        }
    }

    extension XCUICoordinate {
        func tap() {
            click()
        }
    }
#endif
