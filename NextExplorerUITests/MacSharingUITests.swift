#if os(macOS)
    import CoreModels
    import Localization
    import XCTest

    final class MacSharingUITests: MacUITestCase {
        private enum Constants {
            static let editedLabel = "Electricity 2026"
            static let selectAllKey = "a"
        }

        func testAShareLinkMadeFromAFileShowsInShared() {
            let app = launchApp()
            openDocuments(in: app)
            let file = text(Fixture.file, in: app)
            XCTAssertTrue(file.waitToAppear())
            let share = contextMenuItem(L10n.Browse.actionShare, in: app)
            openContextMenu(on: file, in: app, until: share)
            share.click()

            let submit = app.labeledButton(L10n.CreateShare.submit)
            XCTAssertTrue(submit.waitToAppear(), "Create share link opens the share sheet")
            submit.click()
            XCTAssertTrue(
                heading(L10n.CreateShare.titleCreated, in: app).waitToAppear(),
                "Creating the link turns the sheet into Share Created"
            )

            app.labeledButton(L10n.CreateShare.viewInShared).click()
            XCTAssertTrue(submit.waitToVanish(), "View in Shared closes the sheet")
            XCTAssertTrue(
                text(Fixture.file, in: app).waitToAppear(),
                "The new link is listed in Shared"
            )
        }

        func testASharedLinkEditsSavesAndDeletes() {
            let app = launchApp()
            XCTAssertTrue(text(Fixture.folder, in: app).waitToAppear())
            sidebarItem(L10n.Tab.shared, in: app).click()
            let row = app.outlines.staticTexts.showingPart(Self.byMeShare)
            XCTAssertTrue(row.waitToAppear(), "Shared lists the links shared by me")

            let edit = contextMenuItem(L10n.Common.edit, in: app)
            openContextMenu(on: row, in: app, until: edit)
            edit.click()
            let save = app.labeledButton(L10n.EditShare.save)
            XCTAssertTrue(save.waitToAppear(), "Edit opens the share sheet")
            app.typeKey(Constants.selectAllKey, modifierFlags: .command)
            app.typeText(Constants.editedLabel)
            save.click()
            XCTAssertTrue(save.waitToVanish(), "Save closes the sheet")
            XCTAssertTrue(row.exists, "The saved link stays listed")

            openContextMenu(on: row, in: app, until: edit)
            edit.click()
            let label = app.sheets.textFields.firstMatch
            XCTAssertTrue(label.waitToAppear(), "Edit opens again")
            XCTAssertEqual(label.value as? String, Constants.editedLabel, "The saved label comes back")
            app.typeKey(XCUIKeyboardKey.escape, modifierFlags: [])
            XCTAssertTrue(save.waitToVanish(), "Esc closes the sheet")

            openContextMenu(on: row, in: app, until: edit)
            contextMenuItem(L10n.Common.delete, in: app).click()
            let confirm = app.buttons[AccessibilityIdentifiers.Alert.confirm].firstMatch
            XCTAssertTrue(confirm.waitToAppear(), "Deleting a link asks first")
            confirm.click()
            XCTAssertTrue(row.waitToVanish(), "The deleted link leaves Shared")
        }
    }
#endif
