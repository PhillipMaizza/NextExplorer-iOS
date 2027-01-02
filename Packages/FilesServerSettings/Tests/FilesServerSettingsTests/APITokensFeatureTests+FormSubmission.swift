import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesServerSettings
import Foundation
import Localization
import Testing
import TestUtils

extension APITokensFeatureTests {
    @Test(arguments: [
        KeepsPasswordCase(error: .rateLimited, message: L10n.Error.rateLimited),
        KeepsPasswordCase(
            error: .serverMessage(statusCode: 500, message: "The server is busy."),
            message: "The server is busy."
        ),
        KeepsPasswordCase(error: .offline, message: L10n.Error.offline),
    ])
    func anyOtherFailureKeepsThePassword(_ testCase: KeepsPasswordCase) async {
        let store = makeStore(create: { throw testCase.error })

        await openedForm(store, password: TestAccount.password)
        await store.send(.createSubmitted) { $0.isWorking = true }
        await store.receive(\.createResponse.failure) {
            $0.isWorking = false
            $0.errorMessage = testCase.message
        }

        #expect(store.state.dialog?.create?.password == TestAccount.password)
    }

    @Test
    func submittingWhileAnotherActionRunsSendsNothing() async {
        let store = makeStore(initial: {
            $0.dialog = .create(APITokensFeature.CreateForm(name: "ci", password: "x"))
            $0.isWorking = true
        })

        await store.send(.createSubmitted)

        #expect(createCalls.value.isEmpty)
    }

    @Test
    func submittingAnInvalidFormSendsNothing() async {
        let store = makeStore()

        await openedForm(
            store,
            name: String(repeating: "a", count: APITokenLimits.maxNameLength + 1),
            password: TestAccount.password
        )
        await store.send(.createSubmitted)

        #expect(createCalls.value.isEmpty)
    }

    @Test("A name over the limit says so, one at the limit does not", arguments: [
        (APITokenLimits.maxNameLength, String?.none),
        (APITokenLimits.maxNameLength + 1, L10n.ApiTokens.nameTooLong(APITokenLimits.maxNameLength)),
    ])
    func nameLimitIsExplained(length: Int, message: String?) {
        var state = makeStore().state
        state.dialog = .create(APITokensFeature.CreateForm(name: String(repeating: "a", count: length), password: ""))
        #expect(state.createNameError == message)
    }

    @Test
    func cancellingTheFormDropsItAndTheError() async {
        let store = makeStore(initial: {
            $0.dialog = .create(APITokensFeature.CreateForm(name: "ci", password: "x"))
            $0.errorMessage = "x"
        })

        await store.send(.createCancelled) {
            $0.dialog = nil
            $0.errorMessage = nil
        }
    }

    @Test
    func aCreateCancelledInFlightListsTheTokenAndDropsTheSecret() async {
        let gate = AsyncGate()
        let issued = IssuedAPIToken(token: nightly, secret: "s")
        let store = makeStore(create: {
            try await gate.wait()
            return issued
        })

        await openedForm(store, password: TestAccount.password)
        await store.send(.createSubmitted) { $0.isWorking = true }
        await store.send(.createCancelled) { $0.dialog = nil }
        await store.send(.newTokenButtonTapped)
        gate.open()
        await store.receive(\.createResponse.success) {
            $0.isWorking = false
            $0.tokens = [backup, nightly]
        }
    }

    @Test
    func aCreateCancelledInFlightThatFailsLeavesNoError() async {
        let gate = AsyncGate()
        let store = makeStore(create: {
            try await gate.wait()
            throw FilesClientError.offline
        })

        await openedForm(store, password: TestAccount.password)
        await store.send(.createSubmitted) { $0.isWorking = true }
        await store.send(.createCancelled) { $0.dialog = nil }
        gate.open()
        await store.receive(\.createResponse.failure) { $0.isWorking = false }
    }

    @Test
    func dismissingTheSecretForgetsIt() async {
        let store = makeStore(initial: { $0.dialog = .issued(IssuedAPIToken(token: nightly, secret: "s")) })

        await store.send(.issuedDismissed) { $0.dialog = nil }
    }

    @Test
    func renameStartsFromTheCurrentNameAndReplacesTheTokenInPlace() async {
        let renamed = APIToken(
            id: TestAPIToken.id,
            name: "weekly",
            scope: .read,
            createdAt: backup.createdAt
        )
        let store = makeStore(tokens: [backup, nightly], rename: { renamed })

        await store.send(.renameButtonTapped(backup)) { $0.dialog = .rename(.init(
            id: TestAPIToken.id,
            name: "backup"
        )) }
        await store
            .send(.binding(.set(\.renameName, "  weekly "))) {
                $0.dialog.modify(\.some.rename) { $0.name = "  weekly " }
            }
        await store.send(.renameSubmitted) {
            $0.isWorking = true
            $0.lastChange = .rename(.init(id: TestAPIToken.id, name: "  weekly "))
        }
        await store.receive(\.renameResponse.success) {
            $0.isWorking = false
            $0.dialog = nil
            $0.tokens = [renamed, nightly]
        }

        #expect(renameCalls.value == [RenameCall(id: TestAPIToken.id, name: "weekly")])
    }

    @Test
    func savingTheOpenTokensNameKeepsItOpen() async {
        let renamed = APIToken(id: TestAPIToken.id, name: "weekly", scope: .read, createdAt: backup.createdAt)
        let store = makeStore(tokens: [backup, nightly], rename: { renamed })

        await store.send(.tokenTapped(backup)) {
            $0.openTokenID = backup.id
            $0.openTokenName = backup.name
        }
        #expect(!store.state.isOpenTokenNameUnsaved)
        await store.send(.binding(.set(\.openTokenName, "  weekly "))) { $0.openTokenName = "  weekly " }
        await store.send(.tokenNameSaveButtonTapped) {
            $0.isWorking = true
            $0.lastChange = .rename(.init(id: TestAPIToken.id, name: "weekly"))
        }
        await store.receive(\.renameResponse.success) {
            $0.isWorking = false
            $0.tokens = [renamed, nightly]
        }

        #expect(!store.state.isOpenTokenNameUnsaved)
        #expect(renameCalls.value == [RenameCall(id: TestAPIToken.id, name: "weekly")])
    }

    @Test(arguments: ["backup", " backup ", "", "  ", String(repeating: "a", count: APITokenLimits.maxNameLength + 1)])
    func theSameOrAnUnusableNameCannotBeSaved(name: String) async {
        let store = makeStore(initial: {
            $0.openTokenID = TestAPIToken.id
            $0.openTokenName = name
        })

        await store.send(.tokenNameSaveButtonTapped)

        #expect(renameCalls.value.isEmpty)
    }

    @Test
    func closingATokenDropsItsNewName() async {
        let store = makeStore(initial: {
            $0.openTokenID = TestAPIToken.id
            $0.openTokenName = "weekly"
            $0.errorMessage = TestFailure.offline
        })

        await store.send(.tokenClosed) {
            $0.openTokenID = nil
            $0.errorMessage = nil
        }

        #expect(renameCalls.value.isEmpty)
    }

    @Test
    func aNameThatWasNotSavedStaysInTheOpenToken() async {
        let store = makeStore(initial: {
            $0.openTokenID = TestAPIToken.id
            $0.openTokenName = "weekly"
            $0.isWorking = true
        })

        await store.send(.renameResponse(.failure(.offline))) {
            $0.isWorking = false
            $0.errorMessage = FilesClientError.offline.userMessage
        }
        #expect(store.state.isOpenTokenNameUnsaved)
    }

    @Test
    func aRenamedTokenTheListDoesNotHoldLeavesTheListAlone() async {
        let stranger = APIToken(id: "t9", name: "stranger", scope: .read, createdAt: backup.createdAt)
        let store = makeStore(initial: { $0.isWorking = true })

        await store.send(.renameResponse(.success(stranger))) { $0.isWorking = false }
    }

    @Test
    func renameIsRefusedForABlankName() async {
        let store = makeStore()

        await store.send(.renameButtonTapped(backup)) { $0.dialog = .rename(.init(
            id: TestAPIToken.id,
            name: "backup"
        )) }
        await store.send(.binding(.set(\.renameName, "  "))) { $0.dialog.modify(\.some.rename) { $0.name = "  " } }
        await store.send(.renameSubmitted)

        #expect(renameCalls.value.isEmpty)
    }

    @Test
    func aFailedRenameShowsTheMessageAndKeepsTheOldName() async {
        let store = makeStore(rename: { throw FilesClientError.serverMessage(
            statusCode: 404,
            message: "There is no such token on this account."
        ) })

        await store.send(.renameButtonTapped(backup)) { $0.dialog = .rename(.init(
            id: TestAPIToken.id,
            name: "backup"
        )) }
        await store.send(.binding(.set(\.renameName, "x"))) { $0.dialog.modify(\.some.rename) { $0.name = "x" } }
        await store.send(.renameSubmitted) {
            $0.isWorking = true
            $0.lastChange = .rename(.init(id: TestAPIToken.id, name: "x"))
        }
        await store.receive(\.renameResponse.failure) {
            $0.isWorking = false
            $0.dialog = nil
            $0.errorMessage = "There is no such token on this account."
        }

        #expect(store.state.tokens == [backup])
    }

    @Test
    func cancellingARenameClearsItAndTheError() async {
        let store = makeStore(initial: {
            $0.dialog = .rename(.init(id: TestAPIToken.id, name: "x"))
            $0.errorMessage = TestValue.outdated
        })

        await store.send(.renameCancelled) {
            $0.dialog = nil
            $0.errorMessage = nil
        }
    }

    @Test
    func renameAndRevokeDoNotStartWhileAnotherActionRuns() async {
        let store = makeStore(initial: { $0.isWorking = true })

        await store.send(.renameButtonTapped(backup))
        await store.send(.revokeButtonTapped(backup))
    }

    @Test
    func revokeAsksFirstAndCancellingChangesNothing() async {
        let store = makeStore()

        await store.send(.revokeButtonTapped(backup)) { $0.dialog = .revoke(backup) }
        await store.send(.revokeCancelled) { $0.dialog = nil }

        #expect(store.state.tokens == [backup])
        #expect(revokeCalls.value.isEmpty)
    }

    @Test
    func confirmingRevokeSendsTheIdAndRemovesOnlyThatToken() async {
        let store = makeStore(tokens: [backup, nightly], revoke: {})

        await store.send(.revokeButtonTapped(backup)) { $0.dialog = .revoke(backup) }
        await store.send(.revokeConfirmed) {
            $0.dialog = nil
            $0.isWorking = true
            $0.lastChange = .revoke(backup)
        }
        await store.receive(\.revokeResponse.success) {
            $0.isWorking = false
            $0.tokens = [nightly]
        }

        #expect(revokeCalls.value == [TestAPIToken.id])
    }

    @Test
    func aFailedRevokeKeepsTheTokenAndShowsTheMessage() async {
        let store = makeStore(revoke: { throw FilesClientError.rateLimited })

        await store.send(.revokeButtonTapped(backup)) { $0.dialog = .revoke(backup) }
        await store.send(.revokeConfirmed) {
            $0.dialog = nil
            $0.isWorking = true
            $0.lastChange = .revoke(backup)
        }
        await store.receive(\.revokeResponse.failure) {
            $0.isWorking = false
            $0.errorMessage = L10n.Error.rateLimited
        }
        #expect(store.state.tokens == [backup])
        #expect(store.state.changeFailure == L10n.Error.rateLimited)

        await store.send(.changeFailureDismissed) { $0.errorMessage = nil }
    }

    @Test
    func tryingAgainSendsTheFailedRenameOnceMore() async {
        let renamed = APIToken(id: TestAPIToken.id, name: "weekly", scope: .read, createdAt: backup.createdAt)
        let store = makeStore(rename: { renamed }, initial: {
            $0.lastChange = .rename(.init(id: TestAPIToken.id, name: "weekly"))
            $0.errorMessage = TestFailure.offline
        })

        await store.send(.retryChangeButtonTapped) {
            $0.isWorking = true
            $0.errorMessage = nil
        }
        await store.receive(\.renameResponse.success) {
            $0.isWorking = false
            $0.tokens = [renamed]
        }

        #expect(renameCalls.value == [RenameCall(id: TestAPIToken.id, name: "weekly")])
    }

    @Test
    func tryingAgainSendsTheFailedRevokeOnceMore() async {
        let store = makeStore(tokens: [backup, nightly], revoke: {}, initial: {
            $0.lastChange = .revoke(backup)
            $0.errorMessage = TestFailure.offline
        })

        await store.send(.retryChangeButtonTapped) {
            $0.isWorking = true
            $0.errorMessage = nil
        }
        await store.receive(\.revokeResponse.success) {
            $0.isWorking = false
            $0.tokens = [nightly]
        }

        #expect(revokeCalls.value == [TestAPIToken.id])
    }

    @Test
    func tryingAgainDoesNothingWithoutAChangeOrWhileOneRuns() async {
        await makeStore().send(.retryChangeButtonTapped)
        await makeStore(initial: {
            $0.lastChange = .revoke(backup)
            $0.isWorking = true
        }).send(.retryChangeButtonTapped)

        #expect(revokeCalls.value.isEmpty)
    }

    @Test
    func revokeConfirmedWithNothingPendingDoesNothing() async {
        let store = makeStore()

        await store.send(.revokeConfirmed)

        #expect(revokeCalls.value.isEmpty)
    }
}
