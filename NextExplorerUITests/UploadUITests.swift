#if os(iOS)
    import CoreModels
    import Localization
    import XCTest

    final class UploadUITests: UITestCase {
        private enum Constants {
            static let photoCell = "PXGGridLayout-Info"
            static let addPhotos = "Add"
            static let uploadedPhotoPrefix = "IMG_"
        }

        func testAPickedPhotoIsReviewedUploadedAndListed() {
            let app = launchApp()
            let browse = BrowseScreen(app: app)
            openFolder(Fixture.folder, in: browse)
            let uploadedPhoto = app.staticTexts
                .matching(NSPredicate(format: "label BEGINSWITH %@", Constants.uploadedPhotoPrefix))
                .firstMatch
            XCTAssertFalse(uploadedPhoto.exists, "The folder starts without the photo")

            let fromPhotos = app.labeledButton(L10n.Uploads.actionUploadFromPhotos)
            XCTAssertTrue(browse.uploadMenu.waitToAppear())
            openMenu({ browse.uploadMenu.tap() }, until: fromPhotos)
            fromPhotos.tap()

            let photo = app.images.matching(identifier: Constants.photoCell).firstMatch
            XCTAssertTrue(photo.waitToAppear(), "The photo picker lists the library")
            tapCenter(of: photo, in: app)
            let add = app.buttons[Constants.addPhotos].firstMatch
            XCTAssertTrue(add.waitToAppear())
            add.tap()

            XCTAssertTrue(
                app.staticTexts[L10n.Uploads.reviewTitleOne].waitToAppear(),
                "The picked photo is reviewed first"
            )
            let upload = app.buttons.matching(NSPredicate(
                format: "label == %@ AND identifier != %@ AND enabled == true",
                L10n.Uploads.reviewUploadButton,
                AccessibilityIdentifiers.Browse.uploadMenu
            )).firstMatch
            XCTAssertTrue(upload.waitToAppear())
            upload.tap()

            XCTAssertTrue(app.staticTexts[L10n.Uploads.reviewTitleOne].waitToVanish(), "Upload closes the review")
            XCTAssertTrue(app.staticTexts[L10n.Uploads.complete].waitToAppear(), "The upload says it finished")
            XCTAssertTrue(uploadedPhoto.waitToAppear(), "The folder lists the uploaded photo")
        }
    }
#endif
