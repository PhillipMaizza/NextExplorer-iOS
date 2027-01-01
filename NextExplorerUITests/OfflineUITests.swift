#if os(iOS)
    import CoreModels
    import Localization
    import XCTest

    /// Critical path for offline downloads: the Settings row opens the chooser, selecting a file enables
    /// the download, and confirming dismisses the sheet. The mocked graph (`UITestSupport`) provides an
    /// instant `offlineDownloadFile` and an in memory offline store so the flow runs without a backend.
    final class OfflineUITests: UITestCase {
        func testSelectingAFileEnablesDownloadThenDismisses() {
            let app = launchApp(auth: .loggedIn)
            let settings = SettingsScreen(app: app)
            selectTab(TabBar(app: app).settings, until: settings.root)

            let entry = downloadEntry(in: settings, app: app)
            entry.tap()

            let picker = OfflineSelectionScreen(app: app)
            XCTAssertTrue(picker.itemRow("vacation.jpg").waitToAppear())
            XCTAssertFalse(picker.downloadButton.isEnabled, "Download starts disabled with nothing selected")

            picker.itemRow("vacation.jpg").tap()
            XCTAssertTrue(picker.downloadButton.isEnabled, "Selecting a file should enable Download")

            picker.downloadButton.tap()
            XCTAssertTrue(
                entry.waitToAppear(),
                "Confirming should dismiss the picker back to Settings"
            )
        }

        private func downloadEntry(in settings: SettingsScreen, app: XCUIApplication) -> XCUIElement {
            guard settings.listsCategories else {
                XCTAssertTrue(scrollTo(settings.pageRow(.offline), in: app))
                return settings.pageRow(.offline)
            }
            settings.category(L10n.Settings.sectionStorage).tap()
            let button = app.buttons[L10n.Offline.settingsRow].firstMatch
            XCTAssertTrue(scrollTo(button, in: app))
            return button
        }
    }
#endif
