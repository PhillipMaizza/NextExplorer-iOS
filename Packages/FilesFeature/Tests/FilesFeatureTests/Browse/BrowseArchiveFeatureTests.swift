import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

private enum Constants {
    static let password = "secret"
    static let archive = BrowseFixtures.file(TestFile.bundleZip)
    static let other = BrowseFixtures.file(TestFile.aText)
    static let extracted = BrowseFixtures.folder("bundle")
    static let prompt = BrowseFeature.ArchivePasswordPrompt(item: archive, destination: .newFolder)
    static let herePrompt = BrowseFeature.ArchivePasswordPrompt(item: archive, destination: .currentFolder)
    static let entries = [SampleName.notesText]
    static let bundle = BrowseFixtures.file(TestFile.bundleZip, in: SampleName.documents)
}

@Suite(.isolatedDependencies)
@MainActor
struct BrowseArchiveFeatureTests {
    private func state(prompt: BrowseFeature.ArchivePasswordPrompt? = nil) -> BrowseArchiveFeature.State {
        BrowseArchiveFeature.State(archivePasswordPrompt: prompt, serverURL: BrowseTestSupport.serverURL)
    }

    @Test("Closing the progress card hides it while the work keeps running, and the end of the work forgets it")
    func closingTheProgressCardOnlyHidesIt() async {
        var initial = state(prompt: nil)
        initial.inFlight = .fileAction
        initial.fileActionProgressMessage = "Extracting…"
        let store = TestStore(initialState: initial) {
            BrowseArchiveFeature()
        }

        await store.send(.progressCardCloseButtonTapped) {
            $0.closedProgressMessage = "Extracting…"
        }
        await store.send(.archivePasswordRequired(Constants.prompt)) {
            $0.inFlight = []
            $0.fileActionProgressMessage = nil
            $0.closedProgressMessage = nil
            $0.archivePasswordPrompt = Constants.prompt
        }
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
        arguments: [("", true), (Constants.password, false)]
    )
    func passwordNotSent(password: String, canExtract: Bool) async {
        let store = TestStore(initialState: state(prompt: Constants.prompt)) {
            BrowseArchiveFeature()
        }

        await store.send(.archivePasswordSubmitted(password, canExtract: canExtract, screenWork: []))
    }

    @Test("Cancelling the prompt while the password is being tried leaves it up")
    func cancelIgnoredWhileExtracting() async {
        var initial = state(prompt: Constants.prompt)
        initial.inFlight = .fileAction
        let store = TestStore(initialState: initial) {
            BrowseArchiveFeature()
        }

        await store.send(.archivePasswordCancelled(screenWork: .fileAction))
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

    private func store(
        _ initial: BrowseArchiveFeature.State,
        calls: LockIsolated<[String]>,
        failing: FilesClientError? = nil
    ) -> TestStoreOf<BrowseArchiveFeature> {
        TestStore(initialState: initial) {
            BrowseArchiveFeature()
        } withDependencies: {
            $0.filesClient.extractArchiveEntries = { _, item, paths in
                calls.withValue { $0.append("entries \(item.id) \(paths)") }
                if let failing {
                    throw failing
                }
                return [Constants.extracted]
            }
            $0.filesClient.extractZip = { _, item, password in
                calls.withValue { $0.append("zip \(item.id) \(password ?? "-")") }
                if let failing {
                    throw failing
                }
                return Constants.extracted
            }
            $0.filesClient.extractZipHere = { _, item, password in
                calls.withValue { $0.append("here \(item.id) \(password ?? "-")") }
                if let failing {
                    throw failing
                }
                return [Constants.extracted]
            }
            $0.filesClient.compressItems = { _, items in
                calls.withValue { $0.append("compress \(items.map(\.id))") }
                if let failing {
                    throw failing
                }
                return Constants.bundle
            }
        }
    }

    @Test("Each extraction calls its own route and hands the new items to the screen", arguments: [
        (BrowseArchiveFeature.Extraction.entries(Constants.archive, Constants.entries), "entries"),
        (.zip(Constants.prompt), TestKind.archive),
        (.zip(Constants.herePrompt), "here"),
    ])
    func extractionRoutes(extraction: BrowseArchiveFeature.Extraction, route: String) async {
        let calls = LockIsolated<[String]>([])
        let store = store(state(), calls: calls)

        await store.send(.extractRequested(extraction, screenWork: [])) {
            $0.inFlight = .fileAction
            $0.fileActionProgressMessage = L10n.Browse.progressExtracting
        }
        await store.receive(\.extractResponse.success) {
            $0.inFlight = []
            $0.fileActionProgressMessage = nil
        }
        await store.receive(.delegate(.extracted([Constants.extracted])))
        let expected = route == "entries"
            ? "entries \(Constants.archive.id) \(Constants.entries)"
            : "\(route) \(Constants.archive.id) -"
        #expect(calls.value == [expected])
    }

    @Test("Compressing calls the server with the items and hands the archive to the screen")
    func compressReportsUp() async {
        let calls = LockIsolated<[String]>([])
        let store = store(state(), calls: calls)

        await store.send(.compressRequested([Constants.other], screenWork: [])) {
            $0.inFlight = .fileAction
            $0.fileActionProgressMessage = L10n.Browse.progressCompressing
        }
        await store.receive(\.compressResponse.success) {
            $0.inFlight = []
            $0.fileActionProgressMessage = nil
        }
        await store.receive(.delegate(.compressed(Constants.bundle)))
        #expect(calls.value == ["compress \([Constants.other.id])"])
    }

    @Test("Nothing starts while the screen runs a file action", arguments: [
        BrowseArchiveFeature.Action.extractRequested(
            .entries(Constants.archive, Constants.entries),
            screenWork: .fileAction
        ),
        .extractRequested(.zip(Constants.prompt), screenWork: .fileAction),
        .compressRequested([Constants.other], screenWork: .fileAction),
        .archivePasswordSubmitted(Constants.password, canExtract: true, screenWork: .fileAction),
    ])
    func busyScreenStartsNothing(action: BrowseArchiveFeature.Action) async {
        let calls = LockIsolated<[String]>([])
        await store(state(prompt: Constants.prompt), calls: calls).send(action)
        #expect(calls.value.isEmpty)
    }

    @Test("A zip that needs a password, or got a wrong one, asks for it", arguments: [
        FilesClientError.archivePasswordRequired, .archiveInvalidPassword,
    ])
    func zipAsksForItsPassword(error: FilesClientError) async {
        let calls = LockIsolated<[String]>([])
        let store = store(state(), calls: calls, failing: error)

        await store.send(.extractRequested(.zip(Constants.prompt), screenWork: [])) {
            $0.inFlight = .fileAction
            $0.fileActionProgressMessage = L10n.Browse.progressExtracting
        }
        await store.receive(\.archivePasswordRequired) {
            $0.inFlight = []
            $0.fileActionProgressMessage = nil
            $0.archivePasswordPrompt = Constants.prompt
        }
        #expect(calls.value == ["zip \(Constants.archive.id) -"])
    }

    @Test("A submitted password is sent with the prompted archive")
    func passwordIsSent() async {
        let calls = LockIsolated<[String]>([])
        let store = store(state(prompt: Constants.herePrompt), calls: calls)

        await store.send(.archivePasswordSubmitted(Constants.password, canExtract: true, screenWork: [])) {
            $0.inFlight = .fileAction
            $0.fileActionProgressMessage = L10n.Browse.progressExtracting
        }
        await store.receive(\.extractResponse.success) {
            $0.inFlight = []
            $0.fileActionProgressMessage = nil
            $0.archivePasswordPrompt = nil
        }
        await store.receive(.delegate(.extracted([Constants.extracted])))
        #expect(calls.value == ["here \(Constants.archive.id) secret"])
    }

    @Test("A failed extraction closes the prompt and hands the error to the screen")
    func extractionFailureReportsUp() async {
        let calls = LockIsolated<[String]>([])
        let store = store(state(prompt: Constants.prompt), calls: calls, failing: .offline)

        await store.send(.extractRequested(.entries(Constants.archive, Constants.entries), screenWork: [])) {
            $0.inFlight = .fileAction
            $0.fileActionProgressMessage = L10n.Browse.progressExtracting
        }
        await store.receive(\.extractResponse.failure) {
            $0.inFlight = []
            $0.fileActionProgressMessage = nil
            $0.archivePasswordPrompt = nil
        }
        await store.receive(.delegate(.failed(.offline)))
    }

    @Test("Cancelling the prompt while nothing runs closes it")
    func cancelClosesThePrompt() async {
        let store = TestStore(initialState: state(prompt: Constants.prompt)) {
            BrowseArchiveFeature()
        }

        await store.send(.archivePasswordCancelled(screenWork: [])) {
            $0.archivePasswordPrompt = nil
        }
    }
}
