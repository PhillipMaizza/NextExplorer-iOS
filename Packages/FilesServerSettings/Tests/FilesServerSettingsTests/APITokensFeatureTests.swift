import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesServerSettings
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct APITokensFeatureTests {
    typealias Store = TestStoreOf<APITokensFeature>

    struct CreateCall: Equatable, Sendable {
        let name: String
        let scope: APIToken.Scope
        let days: Int?
        let password: String?
    }

    struct RenameCall: Equatable, Sendable {
        let id: String
        let name: String
    }

    let serverURL = SettingsTestSupport.serverURL
    let backup = APIToken(
        id: TestAPIToken.id,
        name: "backup",
        scope: .read,
        createdAt: TestValue.timestampNov10
    )
    let nightly = APIToken(
        id: "t2",
        name: APITokensFeatureConstants.nightlyTokenName,
        scope: .write,
        createdAt: TestValue.timestampNov11,
        expiresAt: "2027-01-01T00:00:00.000Z"
    )
    let wrongPassword = FilesClientError.serverMessage(statusCode: 401, message: "That password is not right.")
    let createCalls = LockIsolated<[CreateCall]>([])
    let renameCalls = LockIsolated<[RenameCall]>([])
    let revokeCalls = LockIsolated<[String]>([])

    func makeStore(
        isPasswordRequired: Bool = true,
        phase: APITokensFeature.Phase = .loaded,
        tokens: [APIToken]? = nil,
        list: @escaping @Sendable () async throws -> [APIToken] = { throw FilesClientError.offline },
        create: @escaping @Sendable () async throws -> IssuedAPIToken = { throw FilesClientError.offline },
        rename: @escaping @Sendable () async throws -> APIToken = { throw FilesClientError.offline },
        revoke: @escaping @Sendable () async throws -> Void = { throw FilesClientError.offline },
        initial: (inout APITokensFeature.State) -> Void = { _ in }
    ) -> Store {
        var state = APITokensFeature.State(
            serverURL: serverURL,
            isPasswordRequired: isPasswordRequired,
            phase: phase,
            tokens: tokens ?? [backup]
        )
        initial(&state)
        let createCalls = createCalls
        let renameCalls = renameCalls
        let revokeCalls = revokeCalls
        return TestStore(initialState: state) {
            APITokensFeature()
        } withDependencies: {
            $0.filesClient.fetchAPITokens = { _ in try await list() }
            $0.filesClient.createAPIToken = { _, name, scope, days, password in
                createCalls
                    .withValue { $0.append(CreateCall(name: name, scope: scope, days: days, password: password)) }
                return try await create()
            }
            $0.filesClient.renameAPIToken = { _, id, name in
                renameCalls.withValue { $0.append(RenameCall(id: id, name: name)) }
                return try await rename()
            }
            $0.filesClient.revokeAPIToken = { _, id in
                revokeCalls.withValue { $0.append(id) }
                try await revoke()
            }
        }
    }

    func tokens(count: Int) -> [APIToken] {
        (0 ..< count)
            .map { APIToken(id: "t\($0)", name: "n\($0)", scope: .read, createdAt: TestValue.timestampNov10) }
    }

    func openedForm(_ store: Store, name: String = "ci", password: String? = nil) async {
        await store.send(.newTokenButtonTapped) { $0.createForm = APITokensFeature.CreateForm() }
        await store.send(.binding(.set(\.createName, name))) { $0.createForm?.name = name }
        if let password {
            await store.send(.binding(.set(\.createPassword, password))) { $0.createForm?.password = password }
        }
    }

    // MARK: Loading

    @Test
    func loadingFillsTheList() async {
        let store = makeStore(phase: .loading, tokens: [], list: { [backup, nightly] })

        await store.send(.task)
        await store.receive(\.listResponse.success) {
            $0.tokens = [backup, nightly]
            $0.phase = .loaded
        }
    }

    @Test
    func tappingATokenOpensItsSheetAndRevokingItCloses() async {
        let store = makeStore(tokens: [backup, nightly])

        await store.send(.tokenTapped(nightly)) {
            $0.openTokenID = nightly.id
            $0.openTokenName = nightly.name
        }
        #expect(store.state.openToken == nightly)
        await store.send(.tokenClosed) { $0.openTokenID = nil }
        await store.send(.tokenTapped(nightly)) {
            $0.openTokenID = nightly.id
            $0.openTokenName = nightly.name
        }
        await store.send(.revokeResponse(.success(nightly.id))) {
            $0.tokens = [backup]
            $0.openTokenID = nil
        }
    }

    @Test
    func anAccountWithNoTokensLoadsAnEmptyList() async {
        let store = makeStore(phase: .loading, tokens: [], list: { [] })

        await store.send(.task)
        await store.receive(\.listResponse.success) { $0.phase = .loaded }
    }

    @Test
    func aFailedLoadShowsTheMessageAndRetryLoadsAgain() async {
        let attempts = LockIsolated(0)
        let store = makeStore(phase: .loading, tokens: [], list: {
            if attempts.withValue({ $0 += 1; return $0 }) == 1 {
                throw FilesClientError
                    .forbidden(message: "This installation runs without accounts, so it issues no tokens.")
            }
            return [backup]
        })

        await store.send(.task)
        await store.receive(\.listResponse.failure) {
            $0.phase = .failed("This installation runs without accounts, so it issues no tokens.")
        }
        await store.send(.retryButtonTapped) { $0.phase = .loading }
        await store.receive(\.listResponse.success) {
            $0.tokens = [backup]
            $0.phase = .loaded
        }
        #expect(attempts.value == 2)
    }

    @Test("A token's expiry is judged at the moment the row draws")
    func expiryFollowsTheClockAtDrawTime() throws {
        let state = APITokensFeature.State(serverURL: serverURL, tokens: [nightly])
        let iso = try #require(nightly.expiresAt)
        let expiry = try #require(ServerTimestamp.date(from: iso))
        let before = withDependencies { $0.date = .constant(MockDate.date) } operation: {
            nightly.isExpired(now: state.now)
        }
        let after = withDependencies { $0.date = .constant(expiry.addingTimeInterval(1)) } operation: {
            nightly.isExpired(now: state.now)
        }
        #expect(!before)
        #expect(after)
    }

    // MARK: Create form

    @Test
    func theFormOpensWithReadAccessAndAnExpiry() async {
        let store = makeStore()

        await store.send(.newTokenButtonTapped) {
            $0.createForm = APITokensFeature.CreateForm(name: "", scope: .read, expiry: .days90, password: "")
        }
    }

    @Test
    func openingTheFormClearsAShownError() async {
        let store = makeStore(initial: { $0.errorMessage = TestValue.outdated })

        await store.send(.newTokenButtonTapped) {
            $0.createForm = APITokensFeature.CreateForm()
            $0.errorMessage = nil
        }
    }

    struct BlockedCase: Sendable {
        let phase: APITokensFeature.Phase
        let count: Int
        let isWorking: Bool
    }

    @Test(arguments: [
        BlockedCase(phase: .loaded, count: 50, isWorking: false),
        BlockedCase(phase: .loading, count: 1, isWorking: false),
        BlockedCase(phase: .failed("x"), count: 1, isWorking: false),
        BlockedCase(phase: .loaded, count: 1, isWorking: true),
    ])
    func theFormDoesNotOpenAtTheLimitBeforeTheListLoadedOrWhileWorking(_ testCase: BlockedCase) async {
        let store = makeStore(
            phase: testCase.phase,
            tokens: tokens(count: testCase.count),
            initial: { $0.isWorking = testCase.isWorking }
        )

        await store.send(.newTokenButtonTapped)
    }

    @Test(arguments: [(0, false), (49, false), (50, true), (51, true)])
    func theLimitIsFiftyTokens(count: Int, isReached: Bool) {
        #expect(makeStore(tokens: tokens(count: count)).state.hasReachedLimit == isReached)
    }

    @Test
    func createNeedsANameAndThePassword() async {
        let store = makeStore()

        await store.send(.newTokenButtonTapped) { $0.createForm = APITokensFeature.CreateForm() }
        #expect(!store.state.isCreateEnabled)

        await store
            .send(.binding(.set(\.createPassword, TestAccount.password))) {
                $0.createForm?.password = TestAccount.password
            }
        #expect(!store.state.isCreateEnabled)

        await store.send(.binding(.set(\.createName, "ci"))) { $0.createForm?.name = "ci" }
        #expect(store.state.isCreateEnabled)
    }

    @Test
    func anAccountWithoutAPasswordIsNotAskedForOne() async {
        let store = makeStore(isPasswordRequired: false)

        await openedForm(store)

        #expect(store.state.isCreateEnabled)
    }

    struct NameCase: Sendable {
        let name: String
        let isValid: Bool
    }

    @Test(arguments: [
        NameCase(name: "", isValid: false),
        NameCase(name: "   \n", isValid: false),
        NameCase(name: "  ci  ", isValid: true),
        NameCase(name: String(repeating: "a", count: 60), isValid: true),
        NameCase(name: String(repeating: "a", count: 61), isValid: false),
        NameCase(name: String(repeating: "a", count: 58) + "\u{1F511}", isValid: true),
        NameCase(name: String(repeating: "a", count: 59) + "\u{1F511}", isValid: false),
    ])
    func aBlankOrTooLongNameIsRefused(_ testCase: NameCase) {
        #expect(APITokensFeature.isValid(name: testCase.name) == testCase.isValid)
    }

    @Test
    func formFieldWritesAreDroppedWhileNoFormIsOpen() async {
        let store = makeStore()

        await store.send(.binding(.set(\.createName, "ghost")))
        await store.send(.binding(.set(\.createScope, .write)))
        await store.send(.binding(.set(\.createExpiry, .never)))
        await store.send(.binding(.set(\.createPassword, TestAccount.password)))
        await store.send(.binding(.set(\.renameName, "ghost")))

        #expect(store.state.createName.isEmpty)
        #expect(store.state.createScope == .read)
        #expect(store.state.createExpiry == .days90)
        #expect(store.state.createPassword.isEmpty)
        #expect(store.state.renameName.isEmpty)
    }

    @Test
    func createSendsTheTrimmedNameScopeExpiryAndPasswordThenShowsTheSecret() async {
        let issued = IssuedAPIToken(token: nightly, secret: TestAPIToken.secret)
        let store = makeStore(create: { issued })

        await store.send(.newTokenButtonTapped) { $0.createForm = APITokensFeature.CreateForm() }
        await store.send(.binding(.set(\.createName, "  nightly  "))) { $0.createForm?.name = "  nightly  " }
        await store.send(.binding(.set(\.createScope, .write))) { $0.createForm?.scope = .write }
        await store.send(.binding(.set(\.createExpiry, .never))) { $0.createForm?.expiry = .never }
        await store
            .send(.binding(.set(\.createPassword, TestAccount.password))) {
                $0.createForm?.password = TestAccount.password
            }
        await store.send(.createSubmitted) { $0.isWorking = true }
        await store.receive(\.createResponse.success) {
            $0.isWorking = false
            $0.createForm = nil
            $0.tokens = [backup, nightly]
            $0.issued = issued
        }

        #expect(createCalls.value == [CreateCall(
            name: APITokensFeatureConstants.nightlyTokenName,
            scope: .write,
            days: nil,
            password: TestAccount.password
        )])
    }

    @Test
    func anAccountWithoutAPasswordSendsNone() async {
        let issued = IssuedAPIToken(token: nightly, secret: "s")
        let store = makeStore(isPasswordRequired: false, create: { issued })

        await openedForm(store, password: "left over")
        await store.send(.createSubmitted) { $0.isWorking = true }
        await store.receive(\.createResponse.success) {
            $0.isWorking = false
            $0.createForm = nil
            $0.tokens = [backup, nightly]
            $0.issued = issued
        }

        #expect(createCalls.value == [CreateCall(name: "ci", scope: .read, days: 90, password: nil)])
    }

    @Test
    func aWrongPasswordKeepsTheFormClearsThePasswordAndShowsTheMessage() async {
        let store = makeStore(create: { throw wrongPassword })

        await openedForm(store, password: TestAccount.rejectedPassword)
        await store.send(.createSubmitted) { $0.isWorking = true }
        await store.receive(\.createResponse.failure) {
            $0.isWorking = false
            $0.createForm?.password = ""
            $0.createForm?.passwordError = "That password is not right."
        }

        #expect(store.state.createForm?.name == "ci")
        #expect(store.state.tokens == [backup])
    }

    struct KeepsPasswordCase: Sendable {
        let error: FilesClientError
        let message: String
    }

    // MARK: Rename

    // MARK: Revoke
}

enum APITokensFeatureConstants {
    static let nightlyTokenName = "nightly"
}
