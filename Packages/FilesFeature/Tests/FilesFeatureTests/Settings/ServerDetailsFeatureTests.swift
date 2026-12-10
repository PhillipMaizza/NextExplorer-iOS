import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct ServerDetailsFeatureTests {
    private let serverURL = TestHost.serverURL

    private func makeState(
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

        await store.send(.updateTapped) { $0.isSaving = true }
        gate.open()
        await store.receive(\.saveResponse.success) {
            $0.isSaving = false
            $0.branding = saved
            $0.nameDraft = TestFolder.rivendell
            $0.$sharedBranding.withLock { $0 = saved }
        }
        await store.receive(\.delegate)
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

        await store.send(.updateTapped) { $0.isSaving = true }
        gate.open()
        await store.receive(\.saveResponse.success) {
            $0.isSaving = false
            $0.branding = saved
            $0.pendingLogoData = nil
            $0.$sharedBranding.withLock { $0 = saved }
        }
        await store.receive(\.delegate)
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

        await store.send(.updateTapped) { $0.isSaving = true }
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

        await store.send(.updateTapped) // guarded: no state change, no effect
    }

    @Test
    func logoPickFailedShowsTheTooLargeMessage() async {
        let store = TestStore(initialState: makeState()) { ServerDetailsFeature() }

        await store.send(.logoPickFailed) {
            $0.errorMessage = L10n.ServerDetails.logoErrorTooLarge
        }
    }
}
