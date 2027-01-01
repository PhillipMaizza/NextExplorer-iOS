import CoreModels
import Localization
import XCTest

// Screen objects: one place per screen for element locators, so a changed identifier or string
// is fixed once. Every property is a live query (recomputed on access), never a cached element.

@MainActor
extension XCUIApplication {
    /// A button matched by its visible label rather than identifier. Menu and context menu items
    /// carry icon derived identifiers (e.g. "checkmark.circle"), so the `app.buttons["Label"]`
    /// subscript, which matches identifiers, misses them.
    func labeledButton(_ label: String) -> XCUIElement {
        buttons.labeled(label)
    }

    func guideTitle(_ title: String) -> XCUIElement {
        descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
    }

    var widenSearchButton: XCUIElement {
        buttons.matching(NSPredicate(format: "label BEGINSWITH %@", L10n.Browse.searchEverywhereTitle)).firstMatch
    }
}

/// Text based matches, so a test never spells out an `NSPredicate` for the common cases. The
/// subscript (`query["x"]`) matches identifiers, which many controls and menu items lack.
@MainActor
extension XCUIElementQuery {
    func labeled(_ text: String) -> XCUIElement {
        matching(NSPredicate(format: "label == %@", text)).firstMatch
    }

    /// The first element showing `text` as its label or its value (table cells expose their text
    /// as a value).
    func showing(_ text: String) -> XCUIElement {
        matching(NSPredicate(format: "label == %@ OR value == %@", text, text)).firstMatch
    }

    /// The first element titled `text`, by label or title (AppKit menu items, windows and radio
    /// buttons expose their text as a title).
    func titled(_ text: String) -> XCUIElement {
        matching(NSPredicate(format: "label == %@ OR title == %@", text, text)).firstMatch
    }

    func containing(_ text: String) -> XCUIElement {
        matching(NSPredicate(format: "label CONTAINS[c] %@", text)).firstMatch
    }

    /// The first element whose label or value contains `text`: a row that joins several facts, on
    /// an iPhone (label) or in a Mac table cell (value).
    func showingPart(_ text: String) -> XCUIElement {
        matching(NSPredicate(format: "label CONTAINS %@ OR value CONTAINS %@", text, text)).firstMatch
    }
}

@MainActor
struct TabBar {
    let app: XCUIApplication
    var browse: XCUIElement {
        tab(AccessibilityIdentifiers.Tab.browse, title: L10n.Tab.browse)
    }

    var favorites: XCUIElement {
        tab(AccessibilityIdentifiers.Tab.favorites, title: L10n.Tab.favorites)
    }

    var shared: XCUIElement {
        tab(AccessibilityIdentifiers.Tab.shared, title: L10n.Tab.shared)
    }

    var downloads: XCUIElement {
        tab(AccessibilityIdentifiers.Tab.downloads, title: L10n.Tab.offline)
    }

    var settings: XCUIElement {
        tab(AccessibilityIdentifiers.Tab.settings, title: L10n.Tab.settings)
    }

    /// A tab by its identifier, or by its title when the tab bar built its items without one:
    /// SwiftUI only hands a tab label's identifier to the bar's button when the tab view is rebuilt
    /// on screen, which a fast launch can miss. An untagged button with the tab's title is a tab.
    /// The iPad sidebar lists its sections as rows rather than buttons, carrying the same identifiers.
    private func tab(_ identifier: String, title: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier == %@ OR (elementType == %d AND identifier == '' AND label == %@)",
            identifier,
            XCUIElement.ElementType.button.rawValue,
            title
        )).firstMatch
    }
}
