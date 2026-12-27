import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesShared
import FilesShareLinks
@testable import FilesSupport
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SharedFeatureTests {
    private let serverURL = TestHost.serverURL

    private func makeShare(id: String = "1", byMe: Bool = true, expiresAt: Date? = nil) -> Share {
        Share(
            id: id,
            shareToken: "tok\(id)",
            ownerId: byMe ? "me" : TestValue.other,
            sourcePath: byMe ? TestPath.documentsReportPDF : nil,
            sourceName: byMe ? nil : TestFile.capitalReportPDF,
            isDirectory: false,
            accessMode: .readonly,
            sharingType: .anyone,
            hasPassword: false,
            expiresAt: expiresAt,
            createdAt: MockDate.date,
            updatedAt: MockDate.date
        )
    }

    // MARK: Happy path

    @Test
    func onAppearLoadsTheByMeSegment() async {
        let share = makeShare()
        let store = TestStore(initialState: SharedFeature.State(serverURL: serverURL)) {
            SharedFeature()
        } withDependencies: {
            $0.filesClient.mySharedLinks = { _ in [share] }
            $0.filesClient.shareableUsers = { _ in [] }
        }

        await store.send(.onAppear) { $0.phases[.byMe] = .loading }
        await store.receive(\.sharesResponse) {
            $0.phases[.byMe] = .loaded
            $0.dataSources[.byMe] = .live
            $0.byMe = [share]
        }
        await store.receive(\.usersResponse)
    }

    @Test
    func offlineFallsBackToTheSavedCopyForTheSegment() async throws {
        let share = makeShare(id: "s1")
        let fetchGate = AsyncGate()
        let usersGate = AsyncGate()
        let cache = try JSONCacheStore.seeded(
            [share],
            forKey: ListCache.key("shares.byMe", serverURL: serverURL),
            fetchedAt: MockDate.date
        )

        let store = TestStore(initialState: SharedFeature.State(serverURL: serverURL)) {
            SharedFeature()
        } withDependencies: {
            $0.jsonCacheStore = cache
            $0.filesClient.mySharedLinks = { _ in
                try await fetchGate.wait()
                throw FilesClientError.offline
            }
            $0.filesClient.shareableUsers = { _ in
                try await usersGate.wait()
                return []
            }
        }

        await store.send(.onAppear) { $0.phases[.byMe] = .loading }
        // The saved copy paints first, then the failed fetch resolves to it under the offline banner.
        await store.receive(\.cachedSharesPainted) {
            $0.byMe = [share]
            $0.phases[.byMe] = .loaded
        }
        fetchGate.open()
        await store.receive(\.sharesResponse)
        await store.receive(\.offlineSharesResolved) {
            $0.phases[.byMe] = .loaded
            $0.dataSources[.byMe] = .cached(fetchedAt: MockDate.date)
        }
        usersGate.open()
        await store.receive(\.usersResponse)
    }

    @Test
    func offlineWithNoSavedCopyShowsTheErrorInstead() async {
        let usersGate = AsyncGate()
        let store = TestStore(initialState: SharedFeature.State(serverURL: serverURL)) {
            SharedFeature()
        } withDependencies: {
            $0.filesClient.mySharedLinks = { _ in throw FilesClientError.offline }
            $0.filesClient.shareableUsers = { _ in
                try await usersGate.wait()
                return []
            }
        }

        await store.send(.onAppear) { $0.phases[.byMe] = .loading }
        await store.receive(\.sharesResponse)
        await store.receive(\.offlineSharesResolved) {
            $0.phases[.byMe] = .failure(.offline)
        }
        usersGate.open()
        await store.receive(\.usersResponse)
    }

    @Test
    func rapidRefreshSupersedesTheInFlightLoadInsteadOfRacingIt() async {
        let share = makeShare()
        let gate = AsyncGate()
        let completions = LockIsolated(0)
        let store = TestStore(initialState: SharedFeature.State(serverURL: serverURL)) {
            SharedFeature()
        } withDependencies: {
            $0.filesClient.mySharedLinks = { _ in
                try await gate.wait()
                completions.withValue { $0 += 1 }
                return [share]
            }
            $0.filesClient.shareableUsers = { _ in [] }
        }

        // Two refreshes before the first byMe load resolves: the second supersedes the first,
        // so a slow stale response can't land after (and clobber) the newer one.
        await store.send(.refreshRequested) { $0.phases[.byMe] = .loading }
        await store.send(.refreshRequested)
        // Cancelling the first load lets its chained users fetch run.
        await store.receive(\.usersResponse)
        gate.open()
        await store.receive(\.sharesResponse) {
            $0.phases[.byMe] = .loaded
            $0.dataSources[.byMe] = .live
            $0.byMe = [share]
        }
        await store.receive(\.usersResponse)

        #expect(completions.value == 1)
    }

    @Test("Switching to With me loads it; coming back to a loaded segment fetches again without the skeleton")
    func switchingSegmentsRevalidatesLoadedOnesSilently() async {
        let byMeShare = makeShare(id: "1")
        let withMeShare = makeShare(id: "2", byMe: false)
        let newShare = makeShare(id: "3")
        let byMeAnswers = LockIsolated([[byMeShare], [byMeShare, newShare]])
        let store = TestStore(initialState: SharedFeature.State(serverURL: serverURL)) {
            SharedFeature()
        } withDependencies: {
            $0.filesClient.mySharedLinks = { _ in byMeAnswers.withValue { $0.removeFirst() } }
            $0.filesClient.sharedWithMeLinks = { _ in [withMeShare] }
            $0.filesClient.shareableUsers = { _ in [] }
        }

        await store.send(.onAppear) { $0.phases[.byMe] = .loading }
        await store.receive(\.sharesResponse) {
            $0.phases[.byMe] = .loaded
            $0.dataSources[.byMe] = .live
            $0.byMe = [byMeShare]
        }
        await store.receive(\.usersResponse)

        await store.send(.segmentChanged(.withMe)) {
            $0.segment = .withMe
            $0.phases[.withMe] = .loading
        }
        await store.receive(\.sharesResponse) {
            $0.phases[.withMe] = .loaded
            $0.dataSources[.withMe] = .live
            $0.withMe = [withMeShare]
        }

        await store.send(.segmentChanged(.byMe)) { $0.segment = .byMe }
        await store.receive(\.sharesResponse) {
            $0.byMe = [byMeShare, newShare]
        }
    }

    @Test("Switching segment closes the inspected item, which belongs to the other table")
    func segmentChangeClosesTheDetail() async throws {
        var state = SharedFeature.State(serverURL: serverURL)
        state.byMe = [makeShare()]
        state.phases = [.byMe: .loaded, .withMe: .loading]
        let id = try #require(state.items(for: .byMe).first?.id)
        state.detail = SharedFeature.Detail(segment: .byMe, id: id)
        #expect(state.isInspectorOpen)
        let store = TestStore(initialState: state) { SharedFeature() }
        await store.send(.segmentChanged(.withMe)) {
            $0.segment = .withMe
            $0.detail = nil
        }
        #expect(!store.state.isInspectorOpen)
    }

    @Test
    func editTappedPresentsTheSheetSeededFromTheShareAndAnUpdateSwapsTheRow() async {
        let share = makeShare(id: "s1", expiresAt: MockDate.date.addingTimeInterval(3_600))
        var state = SharedFeature.State(serverURL: serverURL)
        state.byMe = [share]
        state.phases[.byMe] = .loaded
        let store = TestStore(initialState: state) { SharedFeature() } withDependencies: {
            $0.date = .constant(MockDate.date)
        }

        await store.send(.editButtonTapped(share)) {
            $0.edit = EditShareFeature.State(serverURL: serverURL, share: share, now: MockDate.date)
        }

        let updated = Share(
            id: "s1", shareToken: share.shareToken, ownerId: "me",
            sourcePath: TestPath.documentsReportPDF, isDirectory: false,
            accessMode: .readwrite, sharingType: .anyone, hasPassword: true,
            expiresAt: nil, label: TestFolder.q3Report, createdAt: share.createdAt, updatedAt: MockDate.date
        )
        await store.send(.edit(.presented(.delegate(.updated(updated))))) {
            $0.byMe[id: "s1"] = updated
            $0.edit = nil
            $0.actionSuccessMessage = L10n.EditShare.saved
        }
    }

    @Test
    func deleteFlowRemovesTheShareFromByMe() async {
        let share = makeShare()
        var state = SharedFeature.State(serverURL: serverURL)
        state.byMe = [share]
        state.phases[.byMe] = .loaded

        let store = TestStore(initialState: state) {
            SharedFeature()
        } withDependencies: {
            $0.filesClient.deleteShareLink = { _, _ in }
        }

        await store.send(.deleteButtonTapped(share)) { $0.deleteConfirmationShare = share }
        await store.send(.deleteConfirmed) {
            $0.deleteConfirmationShare = nil
            $0.deletingIDs = [share.id]
        }
        await store.receive(\.deleteResponse) {
            $0.deletingIDs = []
            $0.byMe = []
        }
    }

    @Test
    func aBumpedRevisionReloadsTheCurrentSegment() async {
        let first = makeShare(id: "1")
        let second = makeShare(id: "2")
        var state = SharedFeature.State(serverURL: serverURL)
        state.byMe = [first]
        state.phases[.byMe] = .loaded

        let store = TestStore(initialState: state) {
            SharedFeature()
        } withDependencies: {
            $0.filesClient.mySharedLinks = { _ in [first, second] }
        }

        await store.send(.externalRevisionChanged) {
            $0.phases = [.byMe: .loading]
        }
        await store.receive(\.sharesResponse) {
            $0.phases[.byMe] = .loaded
            $0.dataSources[.byMe] = .live
            $0.byMe = [first, second]
        }
    }

    @Test
    func sortOptionAndDirectionReorderTheList() async {
        let alpha = Share(
            id: "a", shareToken: "a", ownerId: "me", sourcePath: TestFolder.alpha, sourceName: nil,
            isDirectory: true, accessMode: .readonly, sharingType: .anyone, hasPassword: false,
            label: TestFolder.alpha, createdAt: MockDate.date.addingTimeInterval(100), updatedAt: MockDate.date
        )
        let zulu = Share(
            id: "z", shareToken: "z", ownerId: "me", sourcePath: "Zulu", sourceName: nil,
            isDirectory: true, accessMode: .readonly, sharingType: .anyone, hasPassword: false,
            label: "Zulu", createdAt: MockDate.date.addingTimeInterval(200), updatedAt: MockDate.date
        )
        var state = SharedFeature.State(serverURL: serverURL)
        state.byMe = [alpha, zulu]

        let store = TestStore(initialState: state) { SharedFeature() }

        await store.send(.sortOptionChanged(.name)) { $0.sortOption = .name }
        await store.send(.sortDirectionChanged(.ascending)) { $0.sortDirection = .ascending }
        #expect(store.state.displayedShares.map(\.id) == ["a", "z"])

        await store.send(.sortDirectionChanged(.descending)) { $0.sortDirection = .descending }
        #expect(store.state.displayedShares.map(\.id) == ["z", "a"])
    }

    // MARK: Error paths

    @Test
    func theFirstExpiryTickSetsTheClockBeforeAnySharesLoad() async {
        let now = MockDate.date.addingTimeInterval(1_000)
        let store = TestStore(initialState: SharedFeature.State(serverURL: serverURL)) {
            SharedFeature()
        }

        await store.send(.expiryTick(now)) { $0.now = now }
        // A later tick with nothing crossing its expiry leaves the list still.
        await store.send(.expiryTick(now.addingTimeInterval(30)))
    }

    @Test
    func aLoadFailureSurfacesAReadableMessage() async {
        let store = TestStore(initialState: SharedFeature.State(serverURL: serverURL)) {
            SharedFeature()
        } withDependencies: {
            $0.filesClient.mySharedLinks = { _ in throw FilesClientError.sessionExpired }
            $0.filesClient.shareableUsers = { _ in [] }
        }

        await store.send(.onAppear) { $0.phases[.byMe] = .loading }
        await store.receive(\.sharesResponse) {
            $0.phases[.byMe] = .failed(FilesClientError.sessionExpired.userMessage)
        }
        await store.receive(\.usersResponse)
    }

    @Test
    func aFailedDeleteKeepsTheShareAndShowsAnError() async {
        let share = makeShare()
        var state = SharedFeature.State(serverURL: serverURL)
        state.byMe = [share]
        state.deleteConfirmationShare = share

        let store = TestStore(initialState: state) {
            SharedFeature()
        } withDependencies: {
            $0.filesClient.deleteShareLink = { _, _ in throw FilesClientError.server(statusCode: 500) }
        }

        await store.send(.deleteConfirmed) {
            $0.deleteConfirmationShare = nil
            $0.deletingIDs = [share.id]
        }
        await store.receive(\.deleteResponse) {
            $0.deletingIDs = []
            $0.actionErrorMessage = FilesClientError.server(statusCode: 500)
                .message(titled: L10n.Error.deleteFailed)
        }
        #expect(store.state.byMe == [share])
    }
}
