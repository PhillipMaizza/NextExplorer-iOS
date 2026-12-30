import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesTrash
import FolderPickerFeature
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct TrashFeatureTests {
    enum Constants {
        static let retentionDays = 30
    }

    let report = TrashItem(id: "t1", name: SampleName.reportPDF, openPath: "personal/Reports", shareCount: 2)
    let photos = TrashItem(id: "t2", name: SampleName.photos, isDirectory: true, openPath: SampleName.media)
    let notes = TrashItem(id: "t3", name: SampleName.notesText)
    let gone = TrashItem(id: "t4", name: TestFile.goneText, isAvailable: false)

    nonisolated static func listing(_ items: [TrashItem], isEnabled: Bool = true) -> TrashListing {
        TrashListing(isEnabled: isEnabled, retentionDays: Constants.retentionDays, items: items)
    }

    func loadedState(_ items: [TrashItem]) -> TrashFeature.State {
        var state = TrashFeature.State(serverURL: TestHost.serverURL)
        state.phase = .loaded
        state.items = IdentifiedArray(uniqueElements: items)
        state.retentionDays = Constants.retentionDays
        return state
    }

    func store(
        _ state: TrashFeature.State? = nil,
        configure: (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<TrashFeature> {
        TestStore(initialState: state ?? TrashFeature.State(serverURL: TestHost.serverURL)) {
            TrashFeature()
        } withDependencies: {
            configure(&$0)
        }
    }

    // MARK: Load

    @Test("Opening the trash lists its items, the retention and whether it is on")
    func load() async {
        let items = [report, photos]
        let store = store { $0.filesClient.fetchTrash = { _ in Self.listing(items, isEnabled: false) } }

        await store.send(.task) { $0.phase = .loading }
        await store.receive(\.loadResponse.success) {
            $0.phase = .loaded
            $0.items = IdentifiedArray(uniqueElements: items)
            $0.isEnabled = false
            $0.retentionDays = Constants.retentionDays
        }
        await store.send(.task)
    }

    @Test("A failed first load says so, offline says it is offline, and Retry loads again")
    func loadFailure() async {
        let attempts = LockIsolated(0)
        let store = store {
            $0.filesClient.fetchTrash = { _ in
                attempts.withValue { $0 += 1 }
                throw attempts.value == 1 ? FilesClientError.server(statusCode: 500) : FilesClientError.offline
            }
        }

        await store.send(.task) { $0.phase = .loading }
        await store
            .receive(\.loadResponse.failure) { $0.phase = .failed(L10n.Trash.loadFailed, reason: .serverProblem) }
        await store.send(.retryButtonTapped) { $0.phase = .loading }
        await store.receive(\.loadResponse.failure) { $0.phase = .failure(.offline) }
    }

    @Test("A reload that fails keeps the list and says why until one works")
    func reloadFailureKeepsTheList() async {
        let isReachable = LockIsolated(false)
        let store = store(loadedState([report])) { [report] in
            $0.filesClient.fetchTrash = { _ in
                guard isReachable.value else { throw FilesClientError.sessionExpired }
                return Self.listing([report])
            }
        }

        await store.send(.refreshPulled)
        await store.receive(\.loadResponse.failure) {
            $0.refreshFailure = TrashNotice(
                title: L10n.Error.refreshFailed,
                reason: FilesClientError.sessionExpired.userMessage,
                kind: .failure,
                sequence: 1
            )
        }
        isReachable.setValue(true)
        await store.send(.refreshPulled)
        await store.receive(\.loadResponse.success) { $0.refreshFailure = nil }
    }

    // MARK: Open

    @Test("A folder opens inside the trash; a text file opens read only; an unavailable item does nothing")
    func open() async {
        let store = store(loadedState([photos, notes, gone])) {
            $0.filesClient.fetchTrashText = { _, id, path in
                #expect(id == "t3")
                #expect(path.isEmpty)
                return TrashText(name: SampleName.notesText, content: "hi")
            }
        }

        await store.send(.itemButtonTapped(photos)) {
            $0.folder = TrashFolderFeature.State(serverURL: TestHost.serverURL, item: photos)
        }
        await store.send(.folder(.dismiss)) { $0.folder = nil }
        let opened = TrashTextPreview.Opened(itemID: notes.id, path: "", name: SampleName.notesText)
        await store.send(.itemButtonTapped(notes)) { $0.text = .loading(opened) }
        await store.receive(\.textResponse.success) {
            $0.text = .loaded(opened, TrashText(name: SampleName.notesText, content: "hi"))
        }
        await store.send(.textDismissed) { $0.text = .closed }
        await store.send(.itemButtonTapped(gone))
    }

    @Test("The text page closes once its file leaves the trash, and stays while it is there", arguments: [true, false])
    func textPageClosesWhenItsFileLeaves(isStillThere: Bool) async {
        let opened = TrashTextPreview.Opened(itemID: notes.id, path: "", name: SampleName.notesText)
        var state = loadedState([report, notes])
        state.text = .loaded(opened, TrashText(name: SampleName.notesText, content: "hi"))
        let store = store(state)

        let reloaded = isStillThere ? [report, notes, photos] : [report]
        await store.send(.loadResponse(.success(Self.listing(reloaded)))) {
            $0.items = IdentifiedArray(uniqueElements: reloaded)
            if !isStillThere {
                $0.text = .closed
            }
        }
    }

    @Test("A file the editor would not open is not previewed")
    func binaryFileIsNotPreviewed() async {
        let store = store(loadedState([report]))

        await store.send(.itemButtonTapped(report))
    }

    @Test("Open Original Location hands the folder up, the personal space as My Files")
    func openLocation() async {
        let store = store(loadedState([report, photos]))

        await store.send(.openLocationButtonTapped(report))
        await store.receive(.delegate(.openPath(path: "personal/Reports", title: TestFolder.reports)))
        await store.send(.openLocationButtonTapped(photos))
        await store.receive(.delegate(.openPath(path: SampleName.media, title: SampleName.media)))
    }

    // MARK: Restore

    @Test("Restoring an item without share links sends the drop choice, then reloads")
    func restoreWithoutLinks() async {
        let sent = LockIsolated<[ShareLinkChoice]>([])
        let store = store(loadedState([notes])) {
            $0.filesClient.restoreTrash = { _, target, destination, shares, _ in
                #expect(target == .items(["t3"]))
                #expect(destination == nil)
                sent.withValue { $0.append(shares) }
                return TrashActionResult(items: [.init(key: "t3", status: .restored, name: SampleName.notesText)])
            }
            $0.filesClient.fetchTrash = { _ in Self.listing([]) }
        }

        await store.send(.restoreButtonTapped([notes]))
        await store.receive(\.restore.restore) { $0.restore.phase = .inPlace }
        await store.receive(\.restore.response.success) {
            $0.restore.phase = .idle
            $0.restore.notice = TrashNotice(title: L10n.Trash.restored(1), reason: nil, kind: .success, sequence: 1)
        }
        await store.receive(.restore(.delegate(.finished)))
        await store.receive(.delegate(.restored))
        await store.receive(\.loadResponse.success) { $0.items = [] }
        #expect(sent.value == [.drop])
    }

    @Test("Restoring an item with share links asks first and sends the answer")
    func restoreAsksAboutLinks() async {
        let store = store(loadedState([report])) {
            $0.filesClient.restoreTrash = { _, _, _, shares, _ in
                #expect(shares == .restore)
                return TrashActionResult(items: [
                    .init(
                        key: "t1",
                        status: .restored,
                        name: SampleName.reportPDF,
                        restoredName: TestFile.numberedReportPDF,
                        isRenamed: true,
                        sharesRestored: 2
                    ),
                ])
            }
            $0.filesClient.fetchTrash = { _ in Self.listing([]) }
        }

        await store.send(.restoreButtonTapped([report]))
        await store.receive(\.restore.restore) {
            $0.restore.awaitingShareChoice = .init(target: .items(["t1"]), destination: nil, shareCount: 2)
        }
        await store.send(.restore(.shareChoiceMade(.restore))) {
            $0.restore.awaitingShareChoice = nil
            $0.restore.phase = .inPlace
        }
        await store.receive(\.restore.response.success) {
            $0.restore.phase = .idle
            $0.restore.notice = TrashNotice(
                title: L10n.Trash.restored(1),
                reason: [
                    L10n.Trash.renamed(SampleName.reportPDF, TestFile.numberedReportPDF),
                    L10n.Trash.sharesRestored(2),
                ]
                .joined(separator: "\n"),
                kind: .success,
                sequence: 1
            )
        }
        await store.receive(.restore(.delegate(.finished)))
        await store.receive(.delegate(.restored))
        await store.receive(\.loadResponse.success) { $0.items = [] }
    }

    @Test("Dismissing the share link question restores nothing")
    func shareChoiceDismissed() async {
        var state = loadedState([report])
        state.restore.awaitingShareChoice = .init(target: .items(["t1"]), destination: nil, shareCount: 2)
        let store = store(state)

        await store.send(.restore(.shareChoiceDismissed)) { $0.restore.awaitingShareChoice = nil }
    }

    @Test("Restore To picks a folder, then restores into it and reports a refusal")
    func restoreTo() async {
        let store = store(loadedState([notes])) {
            $0.filesClient.restoreTrash = { _, _, destination, _, _ in
                #expect(destination == TestPath.filesRestored)
                return TrashActionResult(items: [.init(
                    key: "t3",
                    status: .destinationForbidden,
                    name: SampleName.notesText
                )])
            }
            $0.filesClient.fetchTrash = { _ in Self.listing([notes]) }
        }

        await store.send(.restoreToButtonTapped([notes]))
        await store.receive(\.restore.restoreTo) {
            $0.restore.awaitingDestination = .init(target: .items(["t3"]), destination: nil, shareCount: 0)
            $0.restore.destinationPicker = DestinationPickerFeature.State(
                serverURL: TestHost.serverURL,
                restoringFrom: "",
                items: [FileItem(trashed: notes.name, isDirectory: false)]
            )
        }
        let confirmed = DestinationPickerFeature.Action.delegate(.confirmed(destination: TestPath.filesRestored))
        await store.send(.restore(.destinationPicker(.presented(confirmed)))) {
            $0.restore.destinationPicker = nil
            $0.restore.awaitingDestination = nil
            $0.restore.phase = .toFolder(progress: nil)
        }
        await store.receive(\.restore.response.success) {
            $0.restore.phase = .idle
            $0.restore.notice = TrashNotice(
                title: L10n.Trash.notRestoredNamed(SampleName.notesText),
                reason: L10n.Trash.failureDestinationForbidden,
                kind: .failure,
                sequence: 1
            )
        }
        await store.receive(.restore(.delegate(.finished)))
        await store.receive(.delegate(.restored))
        await store.receive(\.loadResponse.success)
    }

    @Test("Cancelling a restore into a folder stops the request and reloads")
    func cancelRestoreTo() async {
        var state = loadedState([notes])
        state.restore.awaitingDestination = .init(target: .items(["t3"]), destination: nil, shareCount: 0)
        state.restore.destinationPicker = DestinationPickerFeature.State(
            serverURL: TestHost.serverURL,
            restoringFrom: ""
        )
        let store = store(state) {
            $0.filesClient.restoreTrash = { _, _, _, _, _ in
                try await suspendUntilCancelled()
                return TrashActionResult(items: [])
            }
            $0.filesClient.fetchTrash = { _ in Self.listing([notes]) }
        }

        let confirmed = DestinationPickerFeature.Action.delegate(.confirmed(destination: TestPath.filesRestored))
        await store.send(.restore(.destinationPicker(.presented(confirmed)))) {
            $0.restore.destinationPicker = nil
            $0.restore.awaitingDestination = nil
            $0.restore.phase = .toFolder(progress: nil)
        }
        await store.send(.restore(.cancelButtonTapped)) {
            $0.restore.phase = .idle
        }
        await store.receive(.restore(.delegate(.finished)))
        await store.receive(.delegate(.restored))
        await store.receive(\.loadResponse.success)
    }

    // MARK: Delete for good

    // MARK: Selection

    // MARK: Whole folder
}
