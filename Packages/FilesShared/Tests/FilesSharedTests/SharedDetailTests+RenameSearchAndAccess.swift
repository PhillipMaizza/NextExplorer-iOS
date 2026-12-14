import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesShared
@testable import FilesShareLinks
import FilesSupport
import Foundation
import Localization
import Testing
import TestUtils

extension SharedDetailTests {
    @Test
    func endingARenameWithoutAChangeLeavesWithoutSaving() async {
        let share = roadmap("a")
        let store = TestStore(initialState: state([share])) { SharedFeature() } withDependencies: {
            $0.date = .constant(MockDate.date)
        }

        await store.send(.editPopoverButtonTapped(share, .label)) {
            $0.edit = EditShareFeature.State(
                serverURL: serverURL, share: share, now: MockDate.date, presentation: .popover(.label)
            )
        }
        await store.send(.edit(.presented(.labelEditEnded)))
        await store.receive(.edit(.presented(.delegate(.dismissed))))
        await store.receive(\.editPopoverDismissed) {
            $0.edit = nil
        }
    }

    @Test
    func searchFindsALinkByThePeopleItIsSharedWith() {
        let recipient = Share.previewShareableUsers[0]
        var shared = state([roadmap("a", users: [recipient.id]), roadmap("b", filePath: Constants.filePath)])
        shared.userNames = [recipient.id: recipient.displayName ?? recipient.username]
        shared.searchQuery = String((recipient.displayName ?? recipient.username).prefix(4))

        #expect(shared.displayedShares.map(\.id) == ["a"])
    }

    @Test
    func aSearchHiddenByTheFilterPointsBackToAll() {
        let recipient = Share.previewShareableUsers[0]
        var shared = state([roadmap("a", users: [recipient.id]), roadmap("b", filePath: Constants.filePath)])
        shared.userNames = [recipient.id: recipient.displayName ?? recipient.username]
        shared.filters[.byMe] = .people([recipient.id])
        shared.searchQuery = Constants.filePath

        #expect(shared.isSearchWithoutResults(for: .byMe))
        #expect(shared.noResultsMessage(for: .byMe) == L10n.Shared.noSearchMatchesFiltered(Constants.filePath))

        shared.filters[.byMe] = nil
        shared.searchQuery = Constants.noMatchQuery
        #expect(shared.noResultsMessage(for: .byMe) == L10n.Shared.noSearchMatches(Constants.noMatchQuery))
    }

    @Test
    func aRefreshLetsAFileShareFetchItsSizeAgain() async {
        let file = roadmap("f", filePath: Constants.filePath)
        var initial = state([file], detail: nil)
        initial.requestedShareFileIDs = [file.id]
        let store = TestStore(initialState: initial) { SharedFeature() } withDependencies: {
            $0.filesClient.mySharedLinks = { _ in [file] }
            $0.filesClient.shareableUsers = { _ in [] }
        }

        await store.send(.refreshRequested) {
            $0.phases[.byMe] = .loading
            $0.requestedShareFileIDs = []
        }
        await store.receive(\.sharesResponse) {
            $0.phases[.byMe] = .loaded
            $0.dataSources[.byMe] = .live
        }
        await store.receive(\.usersResponse)
    }

    @Test
    func aRefusedInlineChangeClosesSoTheNextOneGoesThrough() async {
        let expiry = MockDate.date.addingTimeInterval(.hour)
        let share = roadmap("a", expiresAt: expiry)
        let dates = LockIsolated([MockDate.date, expiry])
        let store = TestStore(initialState: state([share])) { SharedFeature() } withDependencies: {
            $0.date = DateGenerator { dates.withValue { $0.count > 1 ? $0.removeFirst() : $0[0] } }
            $0.filesClient.updateShareLink = { _, _, _ in throw FilesClientError.offline }
        }
        var refused = EditShareFeature.State(
            serverURL: serverURL, share: share, now: MockDate.date, presentation: .popover(.inline)
        )
        refused.accessChoice = .canEdit

        await store.send(.accessChoiceChosen(share, .canEdit)) {
            $0.edit = refused
        }
        await store.receive(\.edit.saveButtonTapped) { $0.edit?.fieldError = .pastExpiration }
        await store.receive(.edit(.presented(.delegate(.saveFailed(L10n.CreateShare.errorPastExpiration))))) {
            $0.actionErrorMessage = L10n.CreateShare.errorPastExpiration
        }
        await store.receive(\.editPopoverDismissed) { $0.edit = nil }

        var next = EditShareFeature.State(
            serverURL: serverURL, share: share, now: expiry, presentation: .popover(.inline)
        )
        next.accessChoice = .canEdit

        await store.send(.accessChoiceChosen(share, .canEdit)) {
            $0.edit = next
        }
        await store.receive(\.edit.saveButtonTapped) {
            $0.edit?.stage = .saving
        }
        await store.receive(\.edit.saveResponse.failure) {
            $0.edit?.stage = .editing
            $0.edit?.errorMessage = FilesClientError.offline.userMessage
        }
        await store.receive(.edit(.presented(.delegate(.saveFailed(FilesClientError.offline.userMessage))))) {
            $0.actionErrorMessage = FilesClientError.offline.userMessage
        }
        await store.receive(\.editPopoverDismissed) {
            $0.edit = nil
        }
    }

    @Test
    func choosingAnAccessModeSavesInlineAndReportsAFailure() async {
        let share = roadmap("a")
        let failure = FilesClientError.server(statusCode: 403)
        let gate = AsyncGate()
        let store = TestStore(initialState: state([share])) { SharedFeature() } withDependencies: {
            $0.date = .constant(MockDate.date)
            $0.filesClient.updateShareLink = { _, _, _ in
                try await gate.wait()
                throw failure
            }
        }
        var edit = EditShareFeature.State(
            serverURL: serverURL, share: share, now: MockDate.date, presentation: .popover(.inline)
        )
        edit.accessChoice = .canEdit

        await store.send(.accessChoiceChosen(share, .canDownload))
        await store.send(.accessChoiceChosen(share, .canEdit)) {
            $0.edit = edit
        }
        await store.receive(\.edit.saveButtonTapped) { $0.edit?.stage = .saving }
        await store.send(.accessChoiceChosen(share, .canEdit))
        gate.open()
        await store.receive(\.edit.saveResponse.failure) {
            $0.edit?.stage = .editing
            $0.edit?.errorMessage = failure.userMessage
        }
        await store.receive(.edit(.presented(.delegate(.saveFailed(failure.userMessage))))) {
            $0.actionErrorMessage = failure.userMessage
        }
        await store.receive(\.editPopoverDismissed) {
            $0.edit = nil
        }
    }

    @Test
    func choosingCustomShowsTheSwitchesWithoutSavingAndASwitchSavesFromWhatTheShareAllowed() async {
        let share = roadmap("a")
        let sent = LockIsolated<UpdateShareRequest?>(nil)
        let store = TestStore(initialState: state([share])) { SharedFeature() } withDependencies: {
            $0.date = .constant(MockDate.date)
            $0.filesClient.updateShareLink = { _, _, request in
                sent.setValue(request)
                throw FilesClientError.offline
            }
        }
        var permissions = share.permissions.effective(for: share.accessMode)
        permissions.canUpload = true
        var edit = EditShareFeature.State(
            serverURL: serverURL, share: share, now: MockDate.date, presentation: .popover(.inline)
        )
        edit.accessChoice = .custom
        edit.permissions = permissions

        await store.send(.accessChoiceChosen(share, .custom)) { $0.customShareID = share.id }
        await store.send(.permissionsChosen(share, permissions)) {
            $0.edit = edit
        }
        await store.receive(\.edit.saveButtonTapped) { $0.edit?.stage = .saving }
        await store.receive(\.edit.saveResponse.failure) {
            $0.edit?.stage = .editing
            $0.edit?.errorMessage = FilesClientError.offline.userMessage
        }
        await store.receive(.edit(.presented(.delegate(.saveFailed(FilesClientError.offline.userMessage))))) {
            $0.actionErrorMessage = FilesClientError.offline.userMessage
        }
        await store.receive(\.editPopoverDismissed) {
            $0.edit = nil
        }

        #expect(sent.value?.accessMode == .readwrite)
        #expect(sent.value?.permissions == SharePermissions(
            canDelete: false, canCreateFolders: false, canCreateFiles: false
        ))
    }
}
