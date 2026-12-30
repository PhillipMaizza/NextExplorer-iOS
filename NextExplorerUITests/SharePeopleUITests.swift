#if os(iOS)
    import CoreModels
    import Localization
    import XCTest

    final class SharePeopleUITests: UITestCase {
        func testThePeopleCardSearchesAboveTheKeyboardAndPicksSomeone() throws {
            try XCTSkipUnless(UITestDevice.isPad, "The card is the iPad's; iPhone opens a page")
            XCUIDevice.shared.orientation = .landscapeLeft
            defer { XCUIDevice.shared.orientation = .portrait }
            let app = launchApp(auth: .loggedIn, scenario: .normal)
            let browse = BrowseScreen(app: app)
            openFolder(Fixture.folder, in: browse)
            XCTAssertTrue(scrollTo(browse.row(Fixture.nextFile), in: app))
            openMenu({ browse.row(Fixture.nextFile).longPress() }, until: browse.shareAction)
            browse.shareAction.tap()
            XCTAssertTrue(browse.createShareSubmit.waitToAppear())

            app.labeledButton(L10n.CreateShare.summarySpecificPeople).tap()
            let people = app.descendants(matching: .any)[AccessibilityIdentifiers.Shared.editPeople].firstMatch
            XCTAssertTrue(people.waitToAppear())
            people.tap()

            let search = app.textFields[L10n.CreateShare.addPeople]
            XCTAssertTrue(search.waitToAppear())
            let name = UITestFixture.ManagedUser.jamie.rawValue
            search.typeText(name)
            let person = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", name)).firstMatch
            XCTAssertTrue(person.waitToAppear())
            if app.keyboards.firstMatch.exists {
                XCTAssertLessThan(person.frame.maxY, app.keyboards.firstMatch.frame.minY)
            }
            person.tap()
            XCTAssertTrue(person.isSelected)

            app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.5)).tap()
            XCTAssertTrue(search.waitToVanish())
            XCTAssertTrue(app.staticTexts.containing(L10n.Shared.peopleCount(1)).waitToAppear())
        }
    }
#endif
