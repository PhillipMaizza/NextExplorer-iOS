#if os(macOS)
    import CoreModels
    import Localization
    import XCTest

    /// Base of the Mac XCUITest suites: the critical paths of the Mac app against the same mocked
    /// backend as the iOS suites. Runs on the Mac itself, so it drives the real pointer and keyboard
    /// while it runs. Holds the Mac only locators, constants and flows the suites share.
    class MacUITestCase: UITestCase {
        enum Constants {
            /// AppKit's own menu names (the suite runs in English).
            static let fileMenu = "File"
            static let viewMenu = "View"
            /// What the file tests name a new folder and rename a file to.
            static let newFolderName = "Reports"
            static let renamedFile = "todo.txt"
            static let newFileName = "plan.txt"
            static let newFileText = "First line"
            /// A language other than English, for the live language switch.
            static let otherLanguage = "de"
            static let languageScroll: CGFloat = 120
            /// Shortcut keys: ⌘F top bar search, ⌘K search panel, ⌘R refresh, ⇧⌘G go to folder, ⌘, settings.
            static let findKey = "f"
            static let spotlightKey = "k"
            static let refreshKey = "r"
            static let goToFolderKey = "g"
            static let settingsKey = ","
            static let copyKey = "c"
            static let pasteKey = "v"
            static let undoKey = "z"
            static let settingsSidebarRows = 18
            static let settingsWindowID = "com_apple_SwiftUI_Settings_window"
        }

        /// A by me link and the with me link in the mocked shares.
        static let byMeShare = "Electricity"
        static let withMeShare = "Q1 planning"

        /// Text on screen, matched by label or value: table cells expose their text as a value.
        func text(_ string: String, in app: XCUIApplication) -> XCUIElement {
            app.staticTexts.showing(string)
        }

        /// A section header (a text with the heading trait). `firstMatch` resolves a heading as a
        /// plain element rather than a text and never finds it, so this takes the first of the full match.
        func heading(_ string: String, in app: XCUIApplication) -> XCUIElement {
            app.staticTexts.matching(NSPredicate(format: "label == %@", string)).element(boundBy: 0)
        }

        /// The mocked search's fixed hit. A result row carries its name on the row itself rather
        /// than a separate text.
        func searchHit(in app: XCUIApplication) -> XCUIElement {
            app.descendants(matching: .any)
                .matching(NSPredicate(
                    format: "label CONTAINS %@ OR value CONTAINS %@",
                    Fixture.searchHit,
                    Fixture.searchHit
                ))
                .firstMatch
        }

        /// The dot beside Offline in the sidebar: a run stored files since Offline was last opened.
        /// The row reads it as its value.
        func newFilesDot(in app: XCUIApplication) -> XCUIElement {
            app.buttons
                .matching(NSPredicate(
                    format: "identifier == %@ AND value == %@",
                    AccessibilityIdentifiers.Tab.downloads,
                    L10n.Offline.newFilesBadge
                ))
                .firstMatch
        }

        /// Makes a listed item available offline from its context menu, then waits for the run to
        /// finish (the sidebar dot), so nothing a test does next races the run's last updates. A mocked
        /// folder lists no files of its own, so pinning one stores nothing and shows no dot: pass
        /// `waitsForRun: false` for a folder.
        func pinForOffline(_ name: String, in app: XCUIApplication, waitsForRun: Bool = true) {
            XCTAssertTrue(text(name, in: app).waitToAppear())
            let pin = contextMenuItem(L10n.Browse.actionAvailableOffline, in: app)
            openContextMenu(on: text(name, in: app), in: app, until: pin)
            pin.click()
            if waitsForRun {
                XCTAssertTrue(newFilesDot(in: app).waitToAppear(), "The offline run finishes")
            }
        }

        func contextMenuPanels(in app: XCUIApplication) -> XCUIElementQuery {
            app.children(matching: .any).matching(identifier: AccessibilityIdentifiers.ContextMenu.panel)
        }

        func contextMenuItems(_ title: String, in app: XCUIApplication) -> XCUIElementQuery {
            contextMenuPanels(in: app)
                .descendants(matching: .any)
                .matching(NSPredicate(
                    format: "label == %@ OR label BEGINSWITH %@ OR value == %@",
                    title,
                    "\(title),",
                    title
                ))
        }

        func contextMenuItem(_ title: String, in app: XCUIApplication) -> XCUIElement {
            contextMenuItems(title, in: app).firstMatch
        }

        func openContextMenu(
            on row: XCUIElement,
            in app: XCUIApplication,
            until sentinel: XCUIElement,
            file: StaticString = #filePath,
            line: UInt = #line
        ) {
            scrollTo(row, in: app)
            openMenu({ row.rightClick() }, until: sentinel, file: file, line: line)
        }

        /// A section in the main window's sidebar, a row button found by the tab's identifier.
        func sidebarItem(_ title: String, in app: XCUIApplication) -> XCUIElement {
            let identifiers = [
                L10n.Tab.browse: AccessibilityIdentifiers.Tab.browse,
                L10n.Tab.favorites: AccessibilityIdentifiers.Tab.favorites,
                L10n.Tab.shared: AccessibilityIdentifiers.Tab.shared,
                L10n.Tab.offline: AccessibilityIdentifiers.Tab.downloads,
                L10n.Trash.title: AccessibilityIdentifiers.Tab.trash,
            ]
            return app.buttons[identifiers[title] ?? title].firstMatch
        }

        func goMenuItem(_ title: String, in app: XCUIApplication) -> XCUIElement {
            app.menuBars.menuBarItems[L10n.Menu.go].click()
            return app.menuBars.menuItems[title]
        }

        /// The main window once its title (the folder on screen) reads `title`.
        func windowTitled(_ title: String, in app: XCUIApplication) -> XCUIElement {
            app.windows.titled(title)
        }

        func backButton(in app: XCUIApplication) -> XCUIElement {
            app.buttons.labeled(L10n.Common.back)
        }

        func enabledEnclosingFolder(in app: XCUIApplication) -> XCUIElement {
            app.buttons
                .matching(NSPredicate(format: "label == %@ AND enabled == true", L10n.Menu.enclosingFolder))
                .firstMatch
        }

        /// A segment of `SegmentedPicker`, one button per option.
        func segment(_ title: String, in app: XCUIApplication) -> XCUIElement {
            app.buttons.labeled(title)
        }

        /// Clicks into the table so the window is key: menu commands that act on the visible
        /// screen (⌘F, ⌘R) read it from the key window, which a fresh test launch may not have yet.
        /// Opens the Settings window (its own window on the Mac) with ⌘, until `sentinel` shows. A
        /// fresh launch can drop the first ⌘, while its menu bar is still settling, so the shared
        /// `openMenu` retries it once.
        func openSettingsWindow(in app: XCUIApplication, until sentinel: XCUIElement) {
            openMenu({
                focusWindow(app)
                app.typeKey(Constants.settingsKey, modifierFlags: .command)
            }, until: sentinel)
        }

        /// Lower Settings sidebar rows only exist once scrolled to, so the arrows walk down from Accounts.
        func selectSettingsPane(_ title: String, in app: XCUIApplication) {
            let sidebar = settingsWindow(in: app).buttons
            sidebar.labeled(L10n.Settings.sectionAccounts).click()
            let pane = sidebar.labeled(title)
            var steps = 0
            while !(pane.exists && pane.isHittable), steps < Constants.settingsSidebarRows {
                app.typeKey(XCUIKeyboardKey.downArrow, modifierFlags: [])
                steps += 1
            }
            pane.click()
        }

        func settingsWindow(in app: XCUIApplication) -> XCUIElement {
            app.windows[Constants.settingsWindowID].firstMatch
        }

        func openAccountPanel(in app: XCUIApplication, until sentinel: XCUIElement) {
            let accounts = app.labeledButton(L10n.Settings.sectionAccounts)
            openMenu({ accounts.click() }, until: sentinel)
        }

        func focusWindow(_ app: XCUIApplication) {
            text(Fixture.folder, in: app).click()
        }

        func openDocuments(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
            let folder = text(Fixture.folder, in: app)
            XCTAssertTrue(folder.waitToAppear(file: file, line: line))
            folder.waitToBeHittable(file: file, line: line)
            // The table can still be rebuilding its rows right after launch, which drops the first
            // double click; one retry covers it.
            folder.doubleClick()
            if !enabledEnclosingFolder(in: app).appears(within: UITestTimeout.short) {
                text(Fixture.folder, in: app).doubleClick()
            }
            XCTAssertTrue(enabledEnclosingFolder(in: app).waitToAppear(
                UITestTimeout.standard,
                "Double click should open the folder",
                file: file,
                line: line
            ))
        }
    }
#endif
