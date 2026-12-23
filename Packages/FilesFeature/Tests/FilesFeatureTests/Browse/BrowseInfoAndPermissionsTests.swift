import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesPermissions
import FilesSupport
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowseInfoAndPermissionsTests {
    private let photos = BrowseFixtures.folder(SampleName.photos)

    private func metadata(_ item: FileItem, size: Int64 = 0) -> FileMetadata {
        FileMetadata(
            path: item.id,
            name: item.name,
            kind: item.kind,
            size: size,
            dateModified: MockDate.date.addingTimeInterval(100),
            dateCreated: MockDate.date
        )
    }

    // MARK: Get Info

    @Test("Info on a folder fetches its metadata and the server's disk usage for its path")
    func infoTappedOnAFolderFetchesMetadataAndServerDiskUsage() async {
        let photosMetadata = metadata(photos, size: 4_096)
        let usage = StorageUsage(path: SampleName.photos, size: 30, free: 70, total: 100)
        let usageGate = AsyncGate()
        let usagePaths = LockIsolated<[String]>([])
        let store = BrowseFixtures.store {
            $0.filesClient.fetchMetadata = { _, _ in photosMetadata }
            $0.filesClient.fetchUsage = { _, path in
                usagePaths.withValue { $0.append(path) }
                try await usageGate.wait()
                return usage
            }
        }

        await store.send(.inspector(.infoButtonTapped(photos))) {
            $0.inspector.infoItem = photos
            $0.inspector.infoPhase = .loading
        }
        await store.receive(\.inspector.delegate.tapped)
        await store.receive(\.inspector.infoMetadataResponse.success) {
            $0.inspector.infoPhase = .loaded
            $0.inspector.infoMetadata = photosMetadata
        }
        usageGate.open()
        await store.receive(\.inspector.infoUsageResponse.success) {
            $0.inspector.infoUsage = usage
        }
        #expect(usagePaths.value == [SampleName.photos])
    }

    @Test("Info asked for from the preview belongs to the preview; the inspector's does not")
    func infoFromThePreviewIsMarkedAsThePreviews() async {
        let notes = BrowseFixtures.file(SampleName.notesText, size: 12)
        let notesMetadata = metadata(notes, size: 12)
        var state = BrowseFixtures.state()
        state.inspector.infoItem = photos
        state.inspector.infoPhase = .loaded
        state.preview.previewItem = notes
        let store = BrowseFixtures.store(state) {
            $0.filesClient.fetchMetadata = { _, _ in notesMetadata }
        }
        #expect(!store.state.isInfoFromPreview)

        await store.send(.inspector(.infoButtonTapped(notes))) {
            $0.inspector.infoItem = notes
            $0.inspector.infoPhase = .loading
        }
        await store.receive(\.inspector.delegate.tapped)
        await store.receive(\.inspector.sourceSet) {
            $0.inspector.infoSource = .preview
        }
        await store.receive(\.inspector.infoMetadataResponse.success) {
            $0.inspector.infoPhase = .loaded
            $0.inspector.infoMetadata = notesMetadata
        }
        await store.send(.inspector(.infoDismissed)) {
            $0.inspector.infoItem = nil
            $0.inspector.infoMetadata = nil
            $0.inspector.infoPhase = .idle
            $0.inspector.infoSource = .browse
        }
    }

    @Test("Info on a file fetches its metadata and skips the disk usage")
    func infoTappedOnAFileSkipsTheUsageFetch() async {
        let notes = BrowseFixtures.file(SampleName.notesText, size: 12)
        let notesMetadata = metadata(notes, size: 12)
        let store = BrowseFixtures.store {
            $0.filesClient.fetchMetadata = { _, _ in notesMetadata }
            $0.filesClient.fetchUsage = { _, _ in
                Issue.record("a file's Get Info should not fetch disk usage")
                return StorageUsage()
            }
        }

        await store.send(.inspector(.infoButtonTapped(notes))) {
            $0.inspector.infoItem = notes
            $0.inspector.infoPhase = .loading
        }
        await store.receive(\.inspector.delegate.tapped)
        await store.receive(\.inspector.infoMetadataResponse.success) {
            $0.inspector.infoPhase = .loaded
            $0.inspector.infoMetadata = notesMetadata
        }
    }

    @Test("A usage answer of all zeros is dropped, so the server disk section stays hidden")
    func anAllZeroUsageResponseIsDropped() async {
        var state = BrowseFixtures.state()
        state.inspector.infoUsage = StorageUsage(path: "x", size: 1, free: 1, total: 2)
        let store = BrowseFixtures.store(state)

        await store.send(.inspector(.infoUsageResponse(.success(StorageUsage(
            path: SampleName.photos,
            size: 0,
            free: 0,
            total: 0
        ))))) {
            $0.inspector.infoUsage = nil
        }
    }

    @Test("A failed metadata fetch shows a readable message")
    func infoTappedFailureSurfacesAReadableErrorMessage() async {
        let notes = BrowseFixtures.file(SampleName.notesText)
        let store = BrowseFixtures.store {
            $0.filesClient.fetchMetadata = { _, _ in throw FilesClientError.server(statusCode: 403) }
        }

        await store.send(.inspector(.infoButtonTapped(notes))) {
            $0.inspector.infoItem = notes
            $0.inspector.infoPhase = .loading
        }
        await store.receive(\.inspector.delegate.tapped)
        await store.receive(\.inspector.infoMetadataResponse.failure) {
            $0.inspector.infoPhase = .failed(FilesClientError.server(statusCode: 403).userMessage)
        }
    }

    @Test("Info on another item replaces the one showing, dropping its metadata, usage and error")
    func infoTappedOnADifferentItemWhileOneIsAlreadyShowingReplacesIt() async {
        let documents = BrowseFixtures.folder(SampleName.documents)
        let documentsMetadata = metadata(documents)
        var state = BrowseFixtures.state()
        state.inspector.infoItem = photos
        state.inspector.infoMetadata = metadata(photos)
        state.inspector.infoUsage = StorageUsage(path: SampleName.photos, size: 1, free: 1, total: 2)
        state.inspector.infoPhase = .failed("stale error")
        let usageGate = AsyncGate()
        let store = BrowseFixtures.store(state) {
            $0.filesClient.fetchMetadata = { _, _ in documentsMetadata }
            $0.filesClient.fetchUsage = { _, _ in
                try await usageGate.wait()
                return StorageUsage()
            }
        }

        await store.send(.inspector(.infoButtonTapped(documents))) {
            $0.inspector.infoItem = documents
            $0.inspector.infoMetadata = nil
            $0.inspector.infoUsage = nil
            $0.inspector.infoPhase = .loading
        }
        await store.receive(\.inspector.delegate.tapped)
        await store.receive(\.inspector.infoMetadataResponse.success) {
            $0.inspector.infoPhase = .loaded
            $0.inspector.infoMetadata = documentsMetadata
        }
        usageGate.open()
        // All zeros: dropped, so the usage stays empty.
        await store.receive(\.inspector.infoUsageResponse.success)
    }

    @Test("Dismissing the info clears every part of its state")
    func infoDismissedClearsAllInfoState() async {
        var state = BrowseFixtures.state()
        state.inspector.infoItem = photos
        state.inspector.infoMetadata = metadata(photos)
        state.inspector.infoUsage = StorageUsage(path: SampleName.photos, size: 1, free: 1, total: 2)
        state.inspector.infoPhase = .failed("some error")
        let store = BrowseFixtures.store(state)

        await store.send(.inspector(.infoDismissed)) {
            $0.inspector.infoItem = nil
            $0.inspector.infoMetadata = nil
            $0.inspector.infoUsage = nil
            $0.inspector.infoPhase = .idle
        }
    }

    // MARK: Permissions

    private static let report = BrowseFixtures.file(SampleName.reportPDF, in: SampleName.documents, size: 10)

    private func permissionsState(isAdmin: Bool, in path: String = SampleName.documents) -> BrowseFeature.State {
        let item = BrowseFixtures.file(SampleName.reportPDF, in: path, size: 10)
        let state = BrowseFixtures.loadedState(path, items: [item])
        state.$isAdmin.withLock { $0 = isAdmin }
        return state
    }

    @Test("Permissions presents the sheet for the item, and dismissing it clears it")
    func permissionsTappedPresentsTheSheetSeededFromTheItemAndDismissClearsIt() async {
        let report = Self.report
        let store = BrowseFixtures.store(permissionsState(isAdmin: true))

        await store.send(.permissionsButtonTapped(report)) {
            $0.permissions = PermissionsFeature.State(serverURL: BrowseTestSupport.serverURL, item: report)
        }
        await store.send(.permissions(.dismiss)) {
            $0.permissions = nil
        }
    }

    @Test("Only an admin changes permissions, as the server allows, and never through a share")
    func permissionsNeedAnAdminOutsideShares() async {
        #expect(permissionsState(isAdmin: true).actions(for: Self.report).canEditPermissions)
        #expect(!permissionsState(isAdmin: false).actions(for: Self.report).canEditPermissions)
        let shared = permissionsState(isAdmin: true, in: TestPath.shareToken)
        #expect(!shared.actions(for: shared.items[0]).canEditPermissions)

        let store = BrowseFixtures.store(permissionsState(isAdmin: false))
        await store.send(.permissionsButtonTapped(Self.report))
    }

    // MARK: Permissions

    private nonisolated func permissions(_ path: String, owner: String = TestUser.alice) -> FilePermissions {
        FilePermissions(
            path: path,
            mode: 0o644,
            owner: owner,
            group: TestUser.staff,
            uid: 501,
            gid: 20,
            isDirectory: false
        )
    }

    @Test("The inspector's permissions load after the follow delay and a failure leaves none")
    func infoPermissionsLoadAfterTheFollowDelay() async {
        let clock = TestClock()
        let isFailing = LockIsolated(false)
        let fetched = LockIsolated<[String]>([])
        var state = BrowseFixtures.state()
        state.inspector.infoItem = photos
        let store = BrowseFixtures.store(state) {
            $0.continuousClock = clock
            $0.filesClient.fetchPermissions = { _, path in
                fetched.withValue { $0.append(path) }
                if isFailing.value {
                    throw FilesClientError.offline
                }
                return permissions(path)
            }
        }

        await store.send(.inspector(.infoPermissionsRequested))
        #expect(fetched.value.isEmpty)
        await clock.advance(by: BrowseFeature.Constants.inspectorFollowDelay)
        await store
            .receive(\.inspector.infoPermissionsLoaded) { $0.inspector.infoPermissions = permissions(SampleName.photos)
            }
        #expect(fetched.value == [SampleName.photos])

        isFailing.setValue(true)
        await store.send(.inspector(.infoPermissionsRequested)) { $0.inspector.infoPermissions = nil }
        await clock.advance(by: BrowseFeature.Constants.inspectorFollowDelay)
        await store.receive(\.inspector.infoPermissionsLoaded)
    }

    @Test("A newer permissions request replaces the one still waiting")
    func aNewerPermissionsRequestReplacesTheOneStillWaiting() async {
        let clock = TestClock()
        let fetched = LockIsolated<[String]>([])
        var state = BrowseFixtures.state()
        state.inspector.infoItem = photos
        let store = BrowseFixtures.store(state) {
            $0.continuousClock = clock
            $0.filesClient.fetchPermissions = { _, path in
                fetched.withValue { $0.append(path) }
                return permissions(path)
            }
        }

        await store.send(.inspector(.infoPermissionsRequested))
        await store.send(.inspector(.infoPermissionsRequested))
        await clock.advance(by: BrowseFeature.Constants.inspectorFollowDelay)
        await store
            .receive(\.inspector.infoPermissionsLoaded) { $0.inspector.infoPermissions = permissions(SampleName.photos)
            }
        #expect(fetched.value == [SampleName.photos])
    }

    @Test("Closing the inspector drops its permissions and cancels the one on the way")
    func closingTheInspectorDropsItsPermissions() async {
        let clock = TestClock()
        var state = BrowseFixtures.state()
        state.inspector.infoItem = photos
        state.inspector.infoPermissions = permissions(SampleName.photos)
        let store = BrowseFixtures.store(state) { $0.continuousClock = clock }

        await store.send(.inspector(.infoPermissionsRequested)) { $0.inspector.infoPermissions = nil }
        await store.send(.inspector(.infoDismissed)) { $0.inspector.infoItem = nil }
        await clock.advance(by: BrowseFeature.Constants.inspectorFollowDelay)
    }

    @Test("Asking for permissions with nothing inspected loads nothing")
    func permissionsWithNothingInspectedLoadNothing() async {
        let store = BrowseFixtures.store()
        await store.send(.inspector(.infoPermissionsRequested))
    }
}
