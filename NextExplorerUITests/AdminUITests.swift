#if os(iOS)
    import CoreModels
    import Localization
    import XCTest

    /// The admin pages against the mocked server, in one walk: each lists its seeded variety. Their
    /// empty and failed loads are covered by the reducers' tests; Browse keeps the UI check of both.
    final class AdminUITests: UITestCase {
        private typealias Person = UITestFixture.ManagedUser

        func testEveryAdminPageListsItsSeededData() {
            let app = launchApp()
            let settings = SettingsScreen(app: app)
            let admin = AdminScreen(app: app)

            selectTab(TabBar(app: app).settings, until: settings.root)
            let usersRow = settings.listsCategories
                ? settings.category(L10n.Settings.rowUserManagement)
                : settings.pageRow(.users)
            XCTAssertTrue(scrollTo(usersRow, in: app))
            usersRow.tap()
            for person in Person.allCases {
                XCTAssertTrue(scrollTo(app.staticTexts.showingPart(person.displayName), in: app), "\(person) is listed")
            }
            settings.back.tap()

            if !settings.listsCategories {
                XCTAssertTrue(scrollTo(settings.pageRow(.administration), in: app))
                settings.pageRow(.administration).tap()
            }

            open(L10n.ActivityLog.navigationTitle, on: admin, in: settings)
            XCTAssertTrue(
                scrollTo(app.staticTexts.showingPart(Person.jamie.username), in: app),
                "The newest activity line names who acted"
            )
            settings.back.tap()

            open(L10n.VersionedFiles.navigationTitle, on: admin, in: settings)
            for file in UITestFixture.VersionedFile.allCases {
                XCTAssertTrue(scrollTo(app.staticTexts.showingPart(file.file.name), in: app), "\(file) is listed")
            }
            settings.back.tap()

            open(L10n.Settings.rowAccessRules, on: admin, in: settings)
            for rule in UITestFixture.AccessRulePath.allCases {
                XCTAssertTrue(scrollTo(app.buttons.showingPart(rule.rawValue), in: app), "\(rule) is listed")
            }
        }

        func testLeavingAnAdminPageWithUnsavedEditsAsksFirst() throws {
            try XCTSkipIf(UITestDevice.isPad, "iPad settings ask already")
            let app = launchApp()
            let settings = SettingsScreen(app: app)
            selectTab(TabBar(app: app).settings, until: settings.root)
            let server = app.buttons[AccessibilityIdentifiers.Settings.serverButton].firstMatch
            XCTAssertTrue(server.waitToAppear())
            server.tap()
            open(L10n.Settings.rowBranding, on: AdminScreen(app: app), in: settings)

            let name = app.textFields.firstMatch
            XCTAssertTrue(name.waitToAppear())
            name.tap()
            name.typeText("X")
            settings.back.tap()

            let keepEditing = app.labeledButton(L10n.Common.cancel)
            XCTAssertTrue(app.staticTexts[L10n.Dialog.saveChangesTitle].waitToAppear(), "Back asks about the edits")
            keepEditing.tap()
            XCTAssertTrue(name.waitToAppear())
            settings.back.tap()
            XCTAssertTrue(app.labeledButton(L10n.TextPreview.dontSave).waitToAppear())
            app.labeledButton(L10n.TextPreview.dontSave).tap()
            XCTAssertTrue(name.waitToVanish(), "Leaving without saving goes back")
        }

        private func open(_ title: String, on admin: AdminScreen, in settings: SettingsScreen) {
            let row = settings.listsCategories ? settings.category(title) : admin.row(title)
            XCTAssertTrue(scrollTo(row, in: settings.app), "Settings lists \(title)")
            row.tap()
        }
    }
#endif
