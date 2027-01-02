import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
@testable import FilesServerSettings
import FilesSupport
import Foundation
import Localization
import PhotosUI
import SwiftUI
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct ServerDetailsFeatureTests {
    let serverURL = TestHost.serverURL

    func makeState(
        branding: Branding = Branding(appName: "Explorer", appLogoUrl: Branding.defaultLogoPath)
    ) -> ServerDetailsFeature.State {
        let state = ServerDetailsFeature.State(serverURL: serverURL, branding: branding)
        state.$sharedBranding.withLock { $0 = Branding() }
        return state
    }

    @Test
    func onAppearRefreshesBrandingAndFollowsTheUntouchedNameDraft() async {
        let fetched = Branding(appName: TestFolder.rivendell, appLogoUrl: "/static/logos/custom-logo.png")
        let gate = AsyncGate()
        let store = TestStore(initialState: makeState()) {
            ServerDetailsFeature()
        } withDependencies: {
            $0.filesClient.fetchBranding = { _ in
                try await gate.wait()
                return fetched
            }
        }

        await store.send(.onAppear)
        gate.open()
        await store.receive(\.brandingResponse.success) {
            $0.branding = fetched
            $0.nameDraft = TestFolder.rivendell
            $0.$sharedBranding.withLock { $0 = fetched }
        }
    }

    @Test("A refresh that fails keeps the name and logo already shown")
    func aFailedRefreshKeepsTheBranding() async {
        let store = TestStore(initialState: makeState()) {
            ServerDetailsFeature()
        } withDependencies: {
            $0.filesClient.fetchBranding = { _ in throw FilesClientError.offline }
        }

        await store.send(.onAppear)
        await store.receive(\.brandingResponse.failure)
    }

    @Test
    func onAppearKeepsAnEditedNameDraftEvenWhenBrandingRefreshes() async {
        var state = makeState()
        state.nameDraft = "My Server"
        let fetched = Branding(appName: TestFolder.rivendell, appLogoUrl: Branding.defaultLogoPath)
        let gate = AsyncGate()
        let store = TestStore(initialState: state) {
            ServerDetailsFeature()
        } withDependencies: {
            $0.filesClient.fetchBranding = { _ in
                try await gate.wait()
                return fetched
            }
        }

        await store.send(.onAppear)
        gate.open()
        await store.receive(\.brandingResponse.success) {
            $0.branding = fetched
            $0.$sharedBranding.withLock { $0 = fetched }
        }
        #expect(store.state.nameDraft == "My Server")
        #expect(store.state.isDirty)
    }

    @Test
    func nameChangesAreClampedToTheServerLimitAndMarkTheFormDirty() async {
        let store = TestStore(initialState: makeState()) { ServerDetailsFeature() }

        await store.send(.nameChanged(TestFolder.rivendell)) {
            $0.nameDraft = TestFolder.rivendell
        }
        #expect(store.state.isDirty)

        let long = String(repeating: "x", count: 150)
        await store.send(.nameChanged(long)) {
            $0.nameDraft = String(repeating: "x", count: ServerDetailsFeature.maxNameLength)
        }
    }

    @Test
    func aNameOnlyUpdateSkipsTheLogoUploadAndPublishesTheResult() async {
        var state = makeState()
        state.nameDraft = TestFolder.rivendell
        let saved = Branding(appName: TestFolder.rivendell, appLogoUrl: Branding.defaultLogoPath)
        let gate = AsyncGate()
        let store = TestStore(initialState: state) {
            ServerDetailsFeature()
        } withDependencies: {
            $0.filesClient.uploadServerLogo = { _, _ in
                Issue.record("logo upload should not run for a name-only change")
                return ""
            }
            $0.filesClient.updateBranding = { _, name, logoPath in
                #expect(name == TestFolder.rivendell)
                #expect(logoPath == Branding.defaultLogoPath)
                try await gate.wait()
                return saved
            }
        }

        await store.send(.updateButtonTapped) { $0.isSaving = true }
        gate.open()
        await store.receive(\.saveResponse.success) {
            $0.isSaving = false
            $0.branding = saved
            $0.nameDraft = TestFolder.rivendell
            $0.$sharedBranding.withLock { $0 = saved }
        }
    }

    @Test
    func aPickedLogoIsUploadedThenSavedWithTheReturnedPath() async {
        var state = makeState()
        state.pendingLogoData = Data([0xFF, 0xD8, 0xFF])
        let saved = Branding(appName: "Explorer", appLogoUrl: "/static/logos/custom-logo.jpg")
        let gate = AsyncGate()
        let store = TestStore(initialState: state) {
            ServerDetailsFeature()
        } withDependencies: {
            $0.filesClient.uploadServerLogo = { _, data in
                #expect(data == Data([0xFF, 0xD8, 0xFF]))
                return "/static/logos/custom-logo.jpg"
            }
            $0.filesClient.updateBranding = { _, _, logoPath in
                #expect(logoPath == "/static/logos/custom-logo.jpg")
                try await gate.wait()
                return saved
            }
        }

        await store.send(.updateButtonTapped) { $0.isSaving = true }
        gate.open()
        await store.receive(\.saveResponse.success) {
            $0.isSaving = false
            $0.branding = saved
            $0.pendingLogoData = nil
            $0.$sharedBranding.withLock { $0 = saved }
        }
    }

    @Test
    func aSaveFailureSurfacesAMessageAndLeavesTheSharedBrandingUntouched() async {
        var state = makeState()
        state.nameDraft = TestFolder.rivendell
        let store = TestStore(initialState: state) {
            ServerDetailsFeature()
        } withDependencies: {
            $0.filesClient.updateBranding = { _, _, _ in throw FilesClientError.server(statusCode: 403) }
        }

        await store.send(.updateButtonTapped) { $0.isSaving = true }
        await store.receive(\.saveResponse.failure) {
            $0.isSaving = false
            $0.errorMessage = FilesClientError.server(statusCode: 403).userMessage
        }
        #expect(store.state.sharedBranding == Branding())
    }

    @Test
    func clearingTheNameBlocksSavingAndFlagsAnError() async {
        var state = makeState(branding: Branding(appName: TestFolder.rivendell, appLogoUrl: Branding.defaultLogoPath))
        state.pendingLogoData = Data([0xFF, 0xD8, 0xFF]) // dirty, so only the name gates the save
        let store = TestStore(initialState: state) { ServerDetailsFeature() }

        await store.send(.nameChanged(TestValue.blank)) {
            $0.nameDraft = TestValue.blank
        }
        #expect(store.state.nameError == L10n.ServerDetails.nameErrorEmpty)
        #expect(store.state.isSaveEnabled == false)

        await store.send(.updateButtonTapped) // guarded: no state change, no effect
    }

    @Test
    func aGalleryPickLoadsItsBytesAndClearsTheSelection() async {
        let item = PhotosPickerItem(itemIdentifier: TestValue.photo)
        let bytes = Data("bytes".utf8)
        let store = TestStore(initialState: makeState()) { ServerDetailsFeature() } withDependencies: {
            $0.galleryPhoto.load = { picked in picked == item ? bytes : nil }
        }

        await store.send(.binding(.set(\.galleryItem, item)))
        await store.receive(\.logoBytesChosen, bytes)
        await store.receive(\.logoPickFailed) {
            $0.errorMessage = L10n.ServerDetails.logoErrorTooLarge
        }
    }

    @Test
    func aGalleryPickThatCannotBeLoadedFailsTheLogoPick() async {
        let store = TestStore(initialState: makeState()) { ServerDetailsFeature() }

        await store.send(.binding(.set(\.galleryItem, PhotosPickerItem(itemIdentifier: TestValue.photo))))
        await store.receive(\.logoPickFailed) {
            $0.errorMessage = L10n.ServerDetails.logoErrorTooLarge
        }
    }

    @Test
    func clearingTheGallerySelectionLoadsNothing() async {
        let store = TestStore(initialState: makeState()) { ServerDetailsFeature() }

        await store.send(.binding(.set(\.galleryItem, nil)))
    }

    @Test
    func chosenBytesThatAreNoImageFailTheLogoPick() async {
        let store = TestStore(initialState: makeState()) { ServerDetailsFeature() }

        await store.send(.logoBytesChosen(Data("not an image".utf8)))
        await store.receive(\.logoPickFailed) {
            $0.errorMessage = L10n.ServerDetails.logoErrorTooLarge
        }
    }

    @Test
    func chosenImageBytesBecomeThePendingLogo() async throws {
        let store = TestStore(initialState: makeState()) { ServerDetailsFeature() }
        let encoded = try #require(Data(base64Encoded: TestImage.onePixelPNG))
        let expected = try #require(PlatformImage(data: encoded).flatMap(ServerDetailsFeature.prepareLogo))

        await store.send(.logoBytesChosen(encoded))
        await store.receive(\.logoPicked) {
            $0.pendingLogoData = expected
        }
    }

    @Test
    func chosenImageIsPreparedAsItCame() async throws {
        let store = TestStore(initialState: makeState()) { ServerDetailsFeature() }
        let image = try #require(Data(base64Encoded: TestImage.onePixelPNG).flatMap(PlatformImage.init(data:)))
        let expected = try #require(ServerDetailsFeature.prepareLogo(image))

        await store.send(.logoImageChosen(PickedLogoImage(image)))
        await store.receive(\.logoPicked) {
            $0.pendingLogoData = expected
        }
    }

    @Test
    func chosenFileIsReadAndPreparedLikeBytes() async throws {
        let encoded = try #require(Data(base64Encoded: TestImage.onePixelPNG))
        let expected = try #require(PlatformImage(data: encoded).flatMap(ServerDetailsFeature.prepareLogo))
        let file = URL(fileURLWithPath: "/picked/" + TestID.name())
        let store = TestStore(initialState: makeState()) {
            ServerDetailsFeature()
        } withDependencies: {
            $0.pickedFile.read = { url, maxBytes in
                guard url == file, maxBytes == ServerDetailsFeature.maxLogoSourceBytes else {
                    throw PickedFileError.unreadable
                }
                return encoded
            }
        }

        await store.send(.logoFileChosen(file))
        await store.receive(\.logoPicked) {
            $0.pendingLogoData = expected
        }
    }

    @Test
    func missingChosenFileFailsTheLogoPick() async {
        let store = TestStore(initialState: makeState()) {
            ServerDetailsFeature()
        } withDependencies: {
            $0.pickedFile.read = { _, _ in throw PickedFileError.unreadable }
        }
        let missing = URL(fileURLWithPath: "/picked/" + TestID.name())

        await store.send(.logoFileChosen(missing))
        await store.receive(\.logoPickFailed) {
            $0.errorMessage = L10n.ServerDetails.logoErrorTooLarge
        }
    }

    @Test(arguments: [true, false])
    func cameraTapResolvesPermissionIntoThePicker(isGranted: Bool) async {
        let store = TestStore(initialState: makeState()) {
            ServerDetailsFeature()
        } withDependencies: {
            $0.cameraAccess = CameraAccessClient(resolve: { isGranted })
        }

        await store.send(.cameraButtonTapped)
        await store.receive(\.cameraAccessResolved) {
            $0.picker = isGranted ? .camera : .cameraDenied
        }
    }

    @Test
    func galleryTapShowsTheGalleryAndClosingClearsAnyPicker() async {
        let store = TestStore(initialState: makeState()) { ServerDetailsFeature() }

        await store.send(.galleryButtonTapped) { $0.picker = .gallery }
        await store.send(.pickerClosed) { $0.picker = nil }
        await store.send(.pickerClosed)
    }

    @Test
    func dismissingAPickerThatAnotherReplacedLeavesTheReplacement() async {
        var state = makeState()
        state.picker = .camera
        let store = TestStore(initialState: state) { ServerDetailsFeature() }

        await store.send(.pickerDismissed(.gallery))
        await store.send(.pickerDismissed(.camera)) { $0.picker = nil }
    }
}
