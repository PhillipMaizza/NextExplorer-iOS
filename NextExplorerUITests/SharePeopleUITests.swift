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
            expectAboveTheKeyboard(person, in: app)
            person.tap()
            XCTAssertTrue(person.isSelected)

            app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.5)).tap()
            XCTAssertTrue(search.waitToVanish())
            XCTAssertTrue(app.staticTexts.containing(L10n.Shared.peopleCount(1)).waitToAppear())
        }

        func testTheShareCardsKeepTheirButtonsAboveTheKeyboard() throws {
            try XCTSkipUnless(UITestDevice.isPad, "The cards are the iPad's")
            XCUIDevice.shared.orientation = .landscapeLeft
            defer { XCUIDevice.shared.orientation = .portrait }
            let app = launchApp(auth: .loggedIn, scenario: .normal)
            let item = SharedScreen(app: app).item("Electricity")
            selectTab(TabBar(app: app).shared, until: item)
            item.tap()

            let password = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", L10n.Common.password))
                .firstMatch
            XCTAssertTrue(password.waitToAppear())
            password.tap()
            let toggle = app.switches[L10n.CreateShare.togglePasswordProtect].firstMatch
            XCTAssertTrue(toggle.waitToAppear())
            toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
            let field = app.secureTextFields.firstMatch
            XCTAssertTrue(field.waitToAppear())
            field.tap()
            field.typeText("abc")
            expectAboveTheKeyboard(app.labeledButton(L10n.Common.save), in: app)
            expectAboveTheKeyboard(field, in: app)
            app.labeledButton(L10n.Common.cancel).tap()
            XCTAssertTrue(field.waitToVanish())
        }

        func testAStartedShareLinkIsNeverDroppedWithoutAsking() throws {
            try XCTSkipUnless(UITestDevice.isPad, "The dialog is the iPad's")
            let app = launchApp(auth: .loggedIn, scenario: .normal)
            let browse = BrowseScreen(app: app)
            openFolder(Fixture.folder, in: browse)
            XCTAssertTrue(scrollTo(browse.row(Fixture.nextFile), in: app))
            openMenu({ browse.row(Fixture.nextFile).longPress() }, until: browse.shareAction)
            browse.shareAction.tap()
            XCTAssertTrue(browse.createShareSubmit.waitToAppear())
            let label = app.textFields[L10n.CreateShare.sectionLabel]
            label.tap()
            label.typeText("Trip")

            app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.5)).tap()
            XCTAssertTrue(browse.createShareSubmit.exists, "A tap outside keeps the dialog")

            app.labeledButton(L10n.Common.cancel).tap()
            let question = app.staticTexts[L10n.Dialog.saveChangesTitle]
            XCTAssertTrue(question.waitToAppear())
            app.labeledButton(L10n.TextPreview.dontSave).tap()
            XCTAssertTrue(browse.createShareSubmit.waitToVanish())
        }

        private func expectAboveTheKeyboard(_ element: XCUIElement, in app: XCUIApplication) {
            XCTAssertTrue(element.exists)
            XCTAssertTrue(app.keyboards.firstMatch.waitToAppear())
            XCTAssertLessThanOrEqual(element.frame.maxY, app.keyboards.firstMatch.frame.minY)
        }
    }
#endif
