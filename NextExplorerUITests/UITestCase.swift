import CoreModels
import Localization
import XCTest

/// Base class for the critical path UI tests. Launches the app against the fully mocked,
/// backend free dependency graph wired in `AppFeature.prepareUITestDependencies`, driven
/// entirely through the launch environment so no network, keychain or disk state is touched.
@MainActor
class UITestCase: XCTestCase {
    /// Names the mock backend serves; the browse and search names come from `UITestFixture`,
    /// which the mock app reads too.
    enum Fixture {
        static let folder = UITestFixture.Folder.documents.name
        static let file = UITestFixture.File.notes.name
        static let imageFile = UITestFixture.File.vacation.name
        static let nextFile = UITestFixture.File.proposal.name
        static let fileCopy = "\(UITestFixture.File.notes.stem) (2).txt"
        static let searchQuery = UITestFixture.File.vacation.stem
        /// Part of `file`'s name, so it is among the search results.
        static let fileSearchTerm = UITestFixture.File.notes.stem
        /// Stable first hit the mocked search returns.
        static let searchHit = UITestFixture.File.quarterlyReport.name
        /// The shortest query the app searches (mirrors `FilesClient.minimumSearchTermLength`).
        static let minimumSearchLength = 2
        static let imageSearchHit = UITestFixture.File.beach.name
        /// Hit only a search from the root returns.
        static let widerSearchHit = UITestFixture.File.archiveNotes.name
        /// A folder the mocked backend rejects, driving the create failure path.
        static let failingFolderName = UITestFixture.failingFolderName
        /// A folder used as a long pressable favorite target (folders only can be favorited).
        static let folderAlt = UITestFixture.Folder.photos.name
        typealias Credential = UITestFixture.Credential
        /// A sign in name the mocked login answers with "send a code", the code and recovery code
        /// it then accepts.
        static let secondFactorIdentifier = Credential.secondFactorUser.rawValue
        static let rejectedIdentifier = Credential.rejectedUser.rawValue
        static let validCode = Credential.validCode.rawValue
        static let wrongCode = Credential.wrongCode.rawValue
        static let validRecoveryCode = Credential.recoveryCode.rawValue
        static let accountPassword = Credential.password.rawValue
        static let wrongPassword = Credential.wrongPassword.rawValue
        /// The server address and sign in name the mocked login accepts.
        static let serverHost = UITestFixture.Host.primary.rawValue
        static let accountIdentifier = UITestFixture.SignedInAccount.email.rawValue
        static let otherServerHost = UITestFixture.Host.other.rawValue
    }

    enum Auth: String {
        case loggedOut
        case loggedIn
        case expired
        case locked
    }

    enum Scenario: String {
        case normal
        case empty
        case error
        case sessionExpired
        case gallery
        case slowOperations
    }

    #if os(macOS)
        private var restoreKeyboardLayout: (() -> Void)?
    #endif

    override func setUp() async throws {
        try await super.setUp()
        continueAfterFailure = false
        #if os(macOS)
            restoreKeyboardLayout = KeyboardLayout.useUS()
        #endif
    }

    override func tearDown() async throws {
        #if os(macOS)
            restoreKeyboardLayout?()
            restoreKeyboardLayout = nil
        #endif
        try await super.tearDown()
    }

    /// Taps a tab bar tab, waiting until a sentinel element on that tab appears. Tab switching in
    /// XCUITest can drop the first tap under load, so it retries the tap once before failing.
    func selectTab(
        _ tab: XCUIElement,
        until sentinel: XCUIElement,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertTrue(tab.waitToAppear(UITestTimeout.standard, "Tab should exist", file: file, line: line))
        // A tap can land while the app is still remounting (adding an account rebuilds it), so a
        // few tries before the final wait.
        for _ in 0 ..< UITestTimeout.tabTapAttempts {
            #if os(iOS)
                declineSavePasswordIfShown(in: XCUIApplication())
            #endif
            tapCenter(of: tab)
            if sentinel.appears(within: UITestTimeout.short) {
                return
            }
        }
        XCTAssertTrue(sentinel.waitToAppear(
            UITestTimeout.standard,
            "Tab content should appear",
            file: file,
            line: line
        ))
    }

    /// Taps the element's center by coordinate. On iPhone Duo the tabs sit in the vertical bar and
    /// XCUITest treats the lowest ones as needing a scroll into view; the accessibility scroll it
    /// attempts never returns, hanging the test. A coordinate tap skips that step.
    /// The frame is read once and tapped as an absolute point from the app root, so the element
    /// is not re-resolved mid tap (an element coordinate can come back infinite under load).
    func tapCenter(
        of element: XCUIElement,
        in app: XCUIApplication? = nil,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        // The frame can still be empty while the bar lays out; never fall back to `tap()`, which
        // is the hanging scroll path.
        let hasFrame = NSPredicate { object, _ in
            guard let frame = (object as? XCUIElement)?.frame else { return false }
            return !frame.isEmpty && !frame.isInfinite
        }
        _ = waitUntil(hasFrame, on: element, timeout: UITestTimeout.short)
        let frame = element.frame
        guard !frame.isEmpty, !frame.isInfinite else {
            XCTFail("\(element) has no on screen frame to tap", file: file, line: line)
            return
        }
        (app ?? XCUIApplication()).coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: frame.midX, dy: frame.midY))
            .tap()
    }

    #if os(iOS)
        func openMoreActions(of row: XCUIElement, in app: XCUIApplication, until sentinel: XCUIElement) {
            guard !UITestDevice.isPad else { return openMenu({ row.longPress() }, until: sentinel) }
            let more = app.labeledButton(L10n.Common.more)
            openMenu({ row.longPress() }, until: more)
            more.tap()
            XCTAssertTrue(sentinel.waitToAppear())
        }
    #endif

    /// Runs a gesture that should open a menu (a long press or a menu button tap), then waits for
    /// a sentinel item in that menu. XCUITest occasionally drops the gesture, so it retries once.
    func openMenu(_ open: () -> Void, until sentinel: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        #if os(iOS)
            let app = XCUIApplication()
            let menusBefore = menuLists(in: app).count
        #endif
        open()
        // Two windows before retrying: a menu that opens slowly would otherwise get a second tap
        // on its trigger while already open, and that trigger is no longer hittable.
        if sentinel.appears(within: UITestTimeout.short) || sentinel.appears(within: UITestTimeout.short) {
            return
        }
        #if os(iOS)
            if menuLists(in: app).count > menusBefore {
                XCTAssertTrue(
                    revealMenuItem(sentinel, in: app),
                    "Menu did not show \(sentinel)",
                    file: file,
                    line: line
                )
                return
            }
        #endif
        open()
        XCTAssertTrue(sentinel.waitToAppear(UITestTimeout.standard, "Menu did not open", file: file, line: line))
    }

    /// Scrolls the app up until `element` exists or the swipe budget runs out, for rows a lazy
    /// list only materializes once near the viewport. Returns whether it appeared.
    @discardableResult
    func scrollTo(_ element: XCUIElement, in app: XCUIApplication, maxSwipes: Int = 6) -> Bool {
        var swipes = 0
        // Reachable, not just present: a lazy list materializes a row while it is still under the tab
        // bar, where a tap would land on the bar instead.
        while !(element.exists && element.isHittable), swipes < maxSwipes {
            #if os(iOS)
                swipeUp(in: scrollContainer(in: app))
            #else
                app.scroll(byDeltaX: 0, deltaY: -Self.macScrollStep)
            #endif
            swipes += 1
            // The row appears once the list settles after the swipe, so look again before swiping on.
            _ = element.appears(within: UITestTimeout.pollInterval * 2)
        }
        return element.exists
    }

    #if os(iOS)
        /// The list on screen, so a swipe starts inside it and never on the tab bar floating above it.
        /// The widest one, so on iPad it is the screen's content and not the sidebar beside it: the
        /// content list sits under the sidebar there, so it never reads as hittable and is dragged by
        /// a point in its middle instead.
        private func scrollContainer(in app: XCUIApplication) -> XCUIElement {
            for query in [app.collectionViews, app.tables, app.scrollViews] {
                let shown = query.allElementsBoundByIndex.filter { $0.exists && !$0.frame.isEmpty }
                if let widest = shown.max(by: { $0.frame.width < $1.frame.width }) {
                    return widest
                }
            }
            return app
        }

        func openFolder(_ name: String, in browse: BrowseScreen) {
            XCTAssertTrue(browse.item(name).waitToAppear())
            guard UITestDevice.isPad else {
                openMenu({ browse.item(name).tap() }, until: browse.folderNavigationBar(name))
                return
            }
            for _ in 0 ..< 2 {
                browse.item(name).tap()
                if browse.listedRow(name).waitToVanish(UITestTimeout.standard) {
                    return
                }
            }
            XCTFail("Folder \(name) did not open")
        }

        @discardableResult
        func revealMenuItem(_ item: XCUIElement, in app: XCUIApplication) -> Bool {
            guard let menu = menuLists(in: app).min(by: { $0.frame.width < $1.frame.width }) else { return item.exists }
            for direction in [MenuScroll.down, .up] {
                var swipes = 0
                while !(item.exists && item.isHittable), swipes < UITestTimeout.revealSwipes {
                    drag(menu, direction, in: app)
                    swipes += 1
                    _ = item.appears(within: UITestTimeout.pollInterval * 2)
                }
            }
            return item.exists && item.isHittable
        }

        private enum MenuScroll {
            case down
            case up
        }

        private func menuLists(in app: XCUIApplication) -> [XCUIElement] {
            app.collectionViews.allElementsBoundByIndex.filter {
                $0.exists && !$0.frame.isEmpty && $0.frame.width < app.frame.width * UITestTimeout.menuWidthShare
            }
        }

        private func drag(_ menu: XCUIElement, _ direction: MenuScroll, in app: XCUIApplication) {
            let shown = menu.frame.intersection(app.frame)
            guard !shown.isEmpty else { return }
            let reach = shown.height * UITestTimeout.menuDragShare / 2
            let low = CGVector(dx: shown.midX, dy: shown.midY + reach)
            let high = CGVector(dx: shown.midX, dy: shown.midY - reach)
            let origin = app.coordinate(withNormalizedOffset: .zero)
            let (from, to) = direction == .down ? (low, high) : (high, low)
            origin.withOffset(from).press(forDuration: UITestTimeout.dragPress, thenDragTo: origin.withOffset(to))
        }

        private func swipeUp(in container: XCUIElement) {
            let start = container.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
            let end = container.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2))
            start.press(forDuration: UITestTimeout.dragPress, thenDragTo: end)
        }

        /// iOS's Save Password prompt can come up a moment after a sign in ends and take the next
        /// tap; declined here if it is up, without waiting for it.
        func declineSavePasswordIfShown(in app: XCUIApplication) {
            let notNow = app.alerts.buttons[UITestCase.savePasswordDeclineTitle].firstMatch
            if notNow.exists {
                notNow.tap()
                _ = notNow.waitToVanish(UITestTimeout.short)
            }
        }
    #endif

    /// The button iOS's Save Password prompt offers to decline it (the simulator runs in English).
    static let savePasswordDeclineTitle = "Not Now"

    /// Launches the app with the mock graph enabled. `auth` picks the session state the app
    /// restores on cold launch, `scenario` picks the shape of the mocked file data.
    /// Default CoreAnimation speed multiplier for the suite's SwiftUI animations (flood, focus,
    /// zoom), so their code still runs but finishes near instantly. 0 leaves them at real time.
    static let fastAnimationSpeed: Double = 12

    /// How far one `scrollTo` step scrolls on the Mac, which has no swipe.
    static let macScrollStep: CGFloat = 300

    @discardableResult
    func launchApp(
        auth: Auth = .loggedIn,
        scenario: Scenario = .normal,
        animationSpeed: Double = UITestCase.fastAnimationSpeed,
        landscape: Bool = false,
        legacyDownloads: Bool = false,
        searchOffline: Bool = false,
        offlineLaunch: Bool = false,
        noConnection: Bool = false,
        failing: Set<UITestArea> = [],
        failure: UITestFailure = .network,
        empty: Set<UITestArea> = []
    ) -> XCUIApplication {
        let app = XCUIApplication()
        if !failing.isEmpty {
            app.launchEnvironment[UITestLaunchKey.failingAreas.rawValue] = UITestArea.launchValue(failing)
            app.launchEnvironment[UITestLaunchKey.failure.rawValue] = failure.rawValue
        }
        if !empty.isEmpty {
            app.launchEnvironment[UITestLaunchKey.emptyAreas.rawValue] = UITestArea.launchValue(empty)
        }
        let switches: [(UITestLaunchKey, Bool)] = [
            (.legacyDownloads, legacyDownloads),
            (.searchOffline, searchOffline),
            (.offlineLaunch, offlineLaunch),
            (.noConnection, noConnection),
        ]
        for (key, isOn) in switches where isOn {
            app.launchEnvironment[key.rawValue] = UITestLaunchKey.on
        }
        app.launchEnvironment[UITestLaunchKey.mock.rawValue] = UITestLaunchKey.on
        app.launchEnvironment[UITestLaunchKey.auth.rawValue] = auth.rawValue
        app.launchEnvironment[UITestLaunchKey.scenario.rawValue] = scenario.rawValue
        // UIKit animations (pushes, sheets, alerts, context menus) are always off. A context menu
        // animating beside a sped up window never reported done, so XCUITest waited its full
        // minute for the app to idle on every menu open and close (146 s for a rename test, 25 s
        // now). SwiftUI animations still run, sped up, so their code is exercised. iPhone Duo (two
        // screens) skips the speed up: there a sped up layer left the idle wait hanging too.
        app.launchEnvironment[UITestLaunchKey.disableAnimations.rawValue] = UITestLaunchKey.on
        if animationSpeed > 0, XCUIScreen.screens.count < 2 {
            app.launchEnvironment[UITestLaunchKey.animationSpeed.rawValue] = String(animationSpeed)
        }
        if landscape {
            app.launchEnvironment[UITestLaunchKey.orientation.rawValue] = UITestLaunchKey.landscape
        }
        // Force English so localized visible text the tests match on is deterministic.
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        #if os(macOS)
            // On a CI runner the launched app is not always frontmost, and an inactive app closes a
            // popover at once and can drop a right click: bring it forward before any test acts.
            app.activate()
            XCTAssertTrue(
                waitUntil(
                    NSPredicate(format: "state == %d", XCUIApplication.State.runningForeground.rawValue),
                    on: app
                ),
                "The app should be frontmost"
            )
        #endif
        return app
    }
}
