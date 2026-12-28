#if os(iOS)
    import CoreModels
    import Localization
    import XCTest

    /// Critical path: the Settings tab renders and its controls respond. The mocked preferences and
    /// system settings back every row.
    final class SettingsUITests: UITestCase {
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

        private func changeThumbnailQuality(in app: XCUIApplication) {
            let quality = app.labeledButton(L10n.ThumbnailSettings.quality)
            XCTAssertTrue(quality.waitToAppear(), "Quality shows its number")
            let before = quality.value as? String
            quality.tap()
            let increase = app.labeledButton(L10n.Common.increase)
            XCTAssertTrue(increase.waitToAppear(), "The number opens its card")
            increase.tap()
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.08)).tap()
            XCTAssertTrue(increase.waitToVanish(), "A tap outside closes the card")
            XCTAssertNotEqual(quality.value as? String, before, "The row shows the new number")
            app.labeledButton(L10n.ThumbnailSettings.saveButton).tap()
            XCTAssertTrue(
                app.labeledButton(L10n.TrashSettings.discardButton).waitToVanish(),
                "Saving leaves nothing to discard"
            )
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
            changeThumbnailQuality(in: app)
            back.tap()
            back.tap()
        }
    }
#endif
