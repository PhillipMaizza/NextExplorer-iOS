#if os(iOS)
    import CoreModels
    import XCTest

    /// Critical path: opening a text file, entering edit mode and saving. Runestone's text view is a
    /// custom control, so this drives the Edit/Save toggle rather than typing into the buffer.
    final class EditorUITests: UITestCase {
        func testEditAndSaveTextFile() {
            let app = launchApp(auth: .loggedIn, scenario: .normal)
            let browse = BrowseScreen(app: app)
            XCTAssertTrue(browse.item(Fixture.file).waitToAppear())

            let editor = TextPreviewScreen(app: app)
            // Opening the file is a navigation that XCUITest can occasionally drop under load; retry.
            openMenu({ browse.item(Fixture.file).tap() }, until: editor.editButton)
            editor.editButton.tap()

            XCTAssertTrue(editor.saveButton.waitToAppear(), "Entering edit mode should reveal Save")
            editor.saveButton.tap()

            XCTAssertTrue(editor.editButton.waitToAppear(), "Saving should return to the read only Edit control")
        }

        func testSearchFindsTextInTheFile() {
            let app = launchApp(auth: .loggedIn, scenario: .gallery)
            let browse = BrowseScreen(app: app)
            openFolder(TextPreviewScreen.galleryFolder, in: browse)
            let page = TextPreviewScreen(app: app)
            openMenu({ browse.item(TextPreviewScreen.notesFile).tap() }, until: page.searchButton)
            XCTAssertLessThan(
                page.searchButton.frame.maxX, page.closeButton.frame.minX, "Close stays at the edge, after Search"
            )
            page.searchButton.tap()

            XCTAssertTrue(page.findField.waitToAppear(), "Search opens the find bar")
            page.findField.typeText(TextPreviewScreen.notesText)
            XCTAssertTrue(
                waitUntil(NSPredicate(format: "label == %@", "1 of 1"), on: page.findResult),
                "The find bar counts the match"
            )
        }
    }
#endif
