#if os(iOS)
    import Localization
    import XCTest

    /// Critical path: the Settings tab renders and its controls respond. The mocked preferences and
    /// system settings back every row.
    final class SettingsUITests: UITestCase {
        /// General pushes the language picker, Admin pushes Thumbnails, and the version footer's tip
        /// presents the tip jar.
        func testSettingsPagesAndTheTipJarOpen() {
            let app = launchApp(auth: .loggedIn)
            let settings = SettingsScreen(app: app)
            selectTab(TabBar(app: app).settings, until: settings.root)
            if settings.listsCategories {
                openPanes(settings)
            } else {
                openPages(settings)
            }
            XCTAssertTrue(scrollTo(settings.tipButton, in: app), "The version footer should offer a tip button")
            settings.tipButton.tap()
            XCTAssertTrue(settings.tipJarTitle.waitToAppear(), "Tapping the tip prompt should present the tip jar")
        }

        private func openPanes(_ settings: SettingsScreen) {
            let app = settings.app
            settings.category(L10n.Settings.rowAppearance).tap()
            XCTAssertTrue(
                app.staticTexts[L10n.Language.systemDefault].waitToAppear(),
                "Appearance should list the languages"
            )
            settings.back.tap()

            XCTAssertTrue(scrollTo(settings.category(L10n.Settings.rowThumbnails), in: app))
            settings.category(L10n.Settings.rowThumbnails).tap()
            XCTAssertTrue(
                app.staticTexts[L10n.ThumbnailSettings.subtitle].waitToAppear(),
                "Thumbnails should push its pane"
            )
            settings.back.tap()

            XCTAssertTrue(scrollTo(settings.category(L10n.Settings.sectionInfo), in: app))
            settings.category(L10n.Settings.sectionInfo).tap()
        }

        private func openPages(_ settings: SettingsScreen) {
            let app = settings.app
            let back = app.navigationBars.buttons.firstMatch
            XCTAssertTrue(
                scrollTo(settings.pageRow(.general), in: app),
                "General should be a row on the Settings root"
            )
            settings.pageRow(.general).tap()
            XCTAssertTrue(scrollTo(settings.languageRow, in: app), "Language row should be on the General page")
            settings.languageRow.tap()
            XCTAssertTrue(
                settings.languagePickerSystemDefaultSubtitle.waitToAppear(),
                "Tapping Language should push its picker"
            )
            back.tap()
            back.tap()

            XCTAssertTrue(scrollTo(settings.pageRow(.administration), in: app), "An admin should see the Admin row")
            settings.pageRow(.administration).tap()
            XCTAssertTrue(settings.thumbnailsRow.waitToAppear(), "The Admin page should expose the Thumbnails row")
            settings.thumbnailsRow.tap()
            XCTAssertTrue(settings.thumbnailSettingsTitle.waitToAppear(), "Thumbnails should push its settings screen")
            back.tap()
            back.tap()
        }
    }
#endif
