import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

private enum Constants {
    static let archive = BrowseFixtures.file(FilesFeatureTestValue.bundleName)
    static let other = BrowseFixtures.file(TestFile.aText)
    static let extracted = BrowseFixtures.folder("bundle")
    static let prompt = BrowseFeature.ArchivePasswordPrompt(item: archive, destination: .newFolder)
}

@Suite(.isolatedDependencies)
@MainActor
struct BrowseArchiveFeatureTests {
    private func state(
        prompt: BrowseFeature.ArchivePasswordPrompt? = nil,
        canExtract: Bool = true
    ) -> BrowseArchiveFeature.State {
        BrowseArchiveFeature.State(
            archivePasswordPrompt: prompt,
            serverURL: BrowseTestSupport.serverURL,
            canExtractPromptedArchive: canExtract
        )
    }

    @Test("Asking again for the same archive counts a wrong password, another archive starts over")
    func passwordPromptCountsWrongAttempts() async {
        var wrongOnce = Constants.prompt
        wrongOnce.invalidAttempts = 1
        let otherPrompt = BrowseFeature.ArchivePasswordPrompt(item: Constants.other, destination: .currentFolder)
        var initial = state(prompt: Constants.prompt)
        initial.inFlight = .fileAction
        initial.fileActionProgressMessage = "Extracting…"
        let store = TestStore(initialState: initial) {
            BrowseArchiveFeature()
        }

        await store.send(.archivePasswordRequired(Constants.prompt)) {
            $0.inFlight = []
            $0.fileActionProgressMessage = nil
            $0.archivePasswordPrompt = wrongOnce
        }
        await store.send(.archivePasswordRequired(otherPrompt)) {
            $0.archivePasswordPrompt = otherPrompt
        }
    }

    @Test(
        "A password is not sent when it is empty or the folder no longer allows extracting",
        arguments: [("", true), ("secret", false)]
    )
    func passwordNotSent(password: String, canExtract: Bool) async {
        let store = TestStore(initialState: state(prompt: Constants.prompt, canExtract: canExtract)) {
            BrowseArchiveFeature()
        }

        await store.send(.archivePasswordSubmitted(password))
    }

    @Test("Cancelling the prompt while the password is being tried leaves it up")
    func cancelIgnoredWhileExtracting() async {
        var initial = state(prompt: Constants.prompt)
        initial.inFlight = .fileAction
        let store = TestStore(initialState: initial) {
            BrowseArchiveFeature()
        }

        await store.send(.archivePasswordCancelled)
    }

    @Test("An extraction closes the prompt and hands the new items to the screen")
    func extractionReportsUp() async {
        var initial = state(prompt: Constants.prompt)
        initial.inFlight = .fileAction
        initial.fileActionProgressMessage = "Extracting…"
        let store = TestStore(initialState: initial) {
            BrowseArchiveFeature()
        }

        await store.send(.extractResponse(.success([Constants.extracted]))) {
            $0.inFlight = []
            $0.fileActionProgressMessage = nil
            $0.archivePasswordPrompt = nil
        }
        await store.receive(.delegate(.extracted([Constants.extracted])))
    }

    @Test("A failed compress clears its progress and hands the error to the screen")
    func compressFailureReportsUp() async {
        var initial = state()
        initial.inFlight = .fileAction
        initial.fileActionProgressMessage = "Compressing…"
        let store = TestStore(initialState: initial) {
            BrowseArchiveFeature()
        }

        await store.send(.compressResponse(.failure(.offline))) {
            $0.inFlight = []
            $0.fileActionProgressMessage = nil
        }
        await store.receive(.delegate(.failed(.offline)))
    }
}
