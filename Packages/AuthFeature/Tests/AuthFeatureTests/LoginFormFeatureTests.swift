import AuthClient
@testable import AuthFeature
import ComposableArchitecture
import CoreModels
import Foundation
import Localization
import Testing
import TestUtils

@MainActor
@Suite("LoginFormFeature", .isolatedDependencies)
struct LoginFormFeatureTests {
    private typealias Support = LoginFormTestSupport
    private typealias Store = LoginFormTestSupport.Store

    private func expireConnectionError(_ store: Store, clock: TestClock<Duration>) async {
        await clock.advance(by: .seconds(1))
        await store.receive(\.revertToIdle) { $0.connectionPhase = .idle }
    }

    // MARK: - URL normalization

    struct AcceptedAddress: Sendable {
        let scheme: LoginFormFeature.URLScheme
        let typed: String
        let expected: String
    }

    @Test(
        "A typed address is reduced to scheme, host and port only",
        arguments: [
            AcceptedAddress(scheme: .https, typed: TestHost.nextExplorer, expected: TestHost.nextExplorerURLString),
            AcceptedAddress(
                scheme: .https,
                typed: "\(TestHost.nextExplorer)///",
                expected: TestHost.nextExplorerURLString
            ),
            AcceptedAddress(scheme: .http, typed: "  192.168.1.50:3000  ", expected: LoginFormConstants.lanURLString),
            AcceptedAddress(
                scheme: .http,
                typed: TestHost.nextExplorerURLString,
                expected: "http://\(TestHost.nextExplorer)"
            ),
            AcceptedAddress(
                scheme: .https,
                typed: "example.com/files/photos?sort=name#top",
                expected: TestHost.exampleURLString
            ),
            AcceptedAddress(scheme: .http, typed: "192.168.1.50:3000/inbox", expected: LoginFormConstants.lanURLString),
            AcceptedAddress(scheme: .http, typed: "admin:hunter2@box.local:3000", expected: "http://box.local:3000"),
            AcceptedAddress(scheme: .http, typed: "[::1]:3000", expected: "http://[::1]:3000"),
            AcceptedAddress(scheme: .https, typed: "[2001:db8::1]", expected: "https://[2001:db8::1]"),
            AcceptedAddress(scheme: .http, typed: LoginFormConstants.nasHost, expected: "http://nas"),
            AcceptedAddress(
                scheme: .http,
                typed: LoginFormConstants.boxHostWithPort,
                expected: LoginFormConstants.boxURLString
            ),
        ]
    )
    func normalizedURLAcceptsAndReduces(_ address: AcceptedAddress) {
        let normalized = LoginFormFeature.normalizedURL(scheme: address.scheme, host: address.typed)
        #expect(normalized?.absoluteString == address.expected)
    }

    @Test(
        "An address that is not a plausible server is rejected before any network call",
        arguments: [
            TestValue.blank, "box.local:99999", "box.local:0", "box.local:-1", "box.local:abc", "!!!!", "..", "foo bar",
            "http://", "https://", "-lead.example.com", "exam ple.com", "fe80::1",
        ]
    )
    func normalizedURLRejects(_ typed: String) {
        #expect(LoginFormFeature.normalizedURL(scheme: .https, host: typed) == nil)
    }

    @Test("monkey test: thousands of garbage server inputs never crash, and any URL that survives is clean")
    func normalizedURLFuzzing() {
        var rng = SplitMix64(seed: 0xC0FFEE_0027)
        var survivors = 0
        for _ in 0 ..< 4000 {
            let junk = FuzzStrings.random(using: &rng, maxLength: 60)
            for scheme in [LoginFormFeature.URLScheme.https, .http] {
                // The only hard requirement: this must not trap on any input.
                guard let url = LoginFormFeature.normalizedURL(scheme: scheme, host: junk) else { continue }
                survivors += 1
                #expect(url.scheme == scheme.rawValue)
                #expect(!(url.host ?? "").isEmpty, "host missing for \(junk.debugDescription)")
                #expect(url.path.isEmpty, "path leaked for \(junk.debugDescription): \(url.path)")
                #expect(url.query == nil, "query leaked for \(junk.debugDescription)")
                #expect(url.fragment == nil, "fragment leaked for \(junk.debugDescription)")
                #expect(url.user == nil && url.password == nil, "userinfo leaked for \(junk.debugDescription)")
                if let port = url.port {
                    #expect((1 ... 65535).contains(port), "bad port \(port) for \(junk.debugDescription)")
                }
            }
        }
        #expect(survivors > 0)
    }

    // MARK: - Field length caps

    @Test("A pathological paste into the fields is truncated, never stored whole")
    func fieldsAreLengthCapped() async {
        let store = Support.makeStore(LoginFormFeature.State(), clock: TestClock())

        await store.send(.binding(.set(\.host, String(repeating: "a", count: 5000)))) {
            $0.host = String(repeating: "a", count: 2048)
        }
        await store.receive(\.certificate.lookUpRequested)
        await store.send(.binding(.set(\.identifier, String(repeating: "x", count: 5000)))) {
            $0.identifier = String(repeating: "x", count: 254)
        }
        await store.send(.binding(.set(\.password, String(repeating: "p", count: 5000)))) {
            $0.password = String(repeating: "p", count: 256)
        }
    }

    // MARK: - Testing the connection

    struct ConnectCase: Sendable {
        let host: String
        let status: AuthStatus
        let requestedURL: String
    }

    @Test(
        "A server with a sign in method shows the checkmark, then advances to the credentials page",
        arguments: [
            ConnectCase(
                host: TestHost.nextExplorer,
                status: AuthStatus(localEnabled: true, oidcEnabled: false),
                requestedURL: TestHost.nextExplorerURLString
            ),
            ConnectCase(
                host: LoginFormConstants.ssoHost,
                status: AuthStatus(localEnabled: false, oidcEnabled: true),
                requestedURL: LoginFormConstants.ssoURLString
            ),
            ConnectCase(
                host: "both.example.com",
                status: AuthStatus(localEnabled: true, oidcEnabled: true),
                requestedURL: "https://both.example.com"
            ),
        ]
    )
    func connectionAdvancesToCredentials(_ testCase: ConnectCase) async {
        let clock = TestClock()
        let requested = LockIsolated<[String]>([])
        let store = Support
            .makeStore(LoginFormFeature.State(host: testCase.host), clock: clock) { [status = testCase.status] in
                $0.authClient.fetchStatus = { url in
                    requested.withValue { $0.append(url.absoluteString) }
                    return status
                }
            }

        await store.send(.testConnectionButtonTapped) { $0.connectionPhase = .testing }
        await clock.advance(by: .seconds(0.25))
        await store.receive(\.testConnectionResponse.success) {
            $0.connectionPhase = .success
            $0.authStatus = testCase.status
        }
        await store.receive(\.certificate.lookUpRequested)
        await clock.advance(by: .seconds(0.5))
        await store.receive(\.advanceToCredentials) { $0.currentPage = .credentials }

        #expect(requested.value == [testCase.requestedURL])
    }

    @Test("An empty host never calls the network, shows the invalid address message, then clears it")
    func emptyHostNeverCallsNetwork() async {
        let clock = TestClock()
        let calls = LockIsolated(0)
        let store = Support.makeStore(LoginFormFeature.State(), clock: clock) {
            $0.authClient.fetchStatus = { _ in
                calls.withValue { $0 += 1 }
                return AuthStatus(localEnabled: false, oidcEnabled: false)
            }
        }

        await store.send(.testConnectionButtonTapped) {
            $0.connectionPhase = .failure
            $0.errorMessage = L10n.Login.errorInvalidServer
            $0.invalidFieldsScope = .address
        }
        await Support.revealError(store, clock: clock, message: L10n.Login.errorInvalidServer, highlighting: .address)
        await expireConnectionError(store, clock: clock)

        #expect(calls.value == 0)
    }

    @Test("A server with no sign in method at all shows a readable message, then clears it")
    func noAuthMethodsEnabled() async {
        let clock = TestClock()
        let noMethods = AuthStatus(localEnabled: false, oidcEnabled: false)
        let store = Support.makeStore(LoginFormFeature.State(host: TestHost.nextExplorer), clock: clock) {
            $0.authClient.fetchStatus = { _ in noMethods }
        }

        await store.send(.testConnectionButtonTapped) { $0.connectionPhase = .testing }
        await clock.advance(by: .seconds(0.25))
        await store.receive(\.testConnectionResponse.success) {
            $0.connectionPhase = .failure
            $0.authStatus = noMethods
            $0.errorMessage = L10n.Login.errorNoAuthMethods
        }
        await Support.revealError(store, clock: clock, message: L10n.Login.errorNoAuthMethods)
        await expireConnectionError(store, clock: clock)
    }

    @Test("A failed connection test keeps the unreachable message until the address changes")
    func connectionErrorStaysUntilTheAddressChanges() async {
        let clock = TestClock()
        let store = Support.makeStore(LoginFormFeature.State(host: TestHost.nextExplorer), clock: clock) {
            $0.authClient.fetchStatus = { _ in throw AuthClientError.network(TestFailure.offline) }
        }

        await store.send(.testConnectionButtonTapped) { $0.connectionPhase = .testing }
        await clock.advance(by: .seconds(0.25))
        await store.receive(\.testConnectionResponse.failure) {
            $0.connectionPhase = .failure
            $0.errorMessage = L10n.Login.errorUnreachable
            $0.invalidFieldsScope = .address
        }
        await store.receive(\.certificate.lookUpRequested)
        await Support.revealError(store, clock: clock, message: L10n.Login.errorUnreachable, highlighting: .address)
        await clock.advance(by: .seconds(1))
        await store.receive(\.revertToIdle) { $0.connectionPhase = .idle }

        await clock.advance(by: .seconds(60))
        await store.send(.binding(.set(\.host, TestHost.nextExplorer + "x"))) {
            $0.host = TestHost.nextExplorer + "x"
            $0.errorMessage = nil
            $0.invalidFieldsScope = nil
            $0.errorReveal = .hidden
        }
        await store.receive(\.certificate.lookUpRequested)
    }

    // MARK: - Typing the address

    struct SchemeCase: Sendable {
        let initial: LoginFormFeature.URLScheme
        let typed: String
        let expected: LoginFormFeature.URLScheme
        var kept: String?
    }

    @Test(
        "The scheme picker follows what is typed: a digit means http, a hostname means https, a typed prefix wins",
        arguments: [
            SchemeCase(initial: .https, typed: "192.168.1.50:3000", expected: .http),
            SchemeCase(initial: .http, typed: TestHost.nextExplorer, expected: .https),
            SchemeCase(initial: .https, typed: "http://box.local", expected: .http, kept: "box.local"),
            SchemeCase(initial: .http, typed: "https://box.local", expected: .https, kept: "box.local"),
            SchemeCase(initial: .https, typed: "  HTTP://box.local", expected: .http, kept: "box.local"),
        ]
    )
    func schemeFollowsHost(_ testCase: SchemeCase) async {
        let store = Support.makeStore(LoginFormFeature.State(scheme: testCase.initial), clock: TestClock())

        await store.send(.binding(.set(\.host, testCase.typed))) {
            $0.host = testCase.kept ?? testCase.typed
            $0.schemeChoice = testCase.kept == nil ? .inferred(testCase.expected) : .chosen(testCase.expected)
        }
        await store.receive(\.certificate.lookUpRequested)
    }

    struct PortHintCase: Sendable {
        let scheme: LoginFormFeature.URLScheme
        let host: String
        let expected: Bool
    }

    @Test(
        "The port hint shows for a typed http address without a port, whatever has focus",
        arguments: [
            PortHintCase(scheme: .http, host: "192.168.1.50", expected: true),
            PortHintCase(scheme: .http, host: "192.168.1.50/files", expected: true),
            PortHintCase(scheme: .http, host: "192.168.1.50:3000", expected: false),
            PortHintCase(scheme: .http, host: "192.168.1.50:3000/files", expected: false),
            PortHintCase(scheme: .http, host: "  ", expected: false),
            PortHintCase(scheme: .https, host: TestHost.server, expected: false),
        ]
    )
    func missingPortHint(_ testCase: PortHintCase) {
        let state = LoginFormFeature.State(scheme: testCase.scheme, host: testCase.host)
        #expect(state.showsMissingPortHint == testCase.expected)
    }

    @Test("Credentials and code submit only with their required input")
    func submitReadiness() {
        var state = LoginFormFeature.State(scheme: .https, host: TestHost.server)
        #expect(!state.canSubmitCredentials && !state.secondFactor.canSubmit && state.canAddCertificate)
        state.identifier = "  "
        state.password = "x"
        state.secondFactor.code = " 123456 "
        #expect(!state.canSubmitCredentials && state.secondFactor.canSubmit)
        state.identifier = "a"
        state.secondFactor.phase = .submitting
        #expect(state.canSubmitCredentials && !state.secondFactor.canSubmit)
        state.certificate.inUse = nil
        state.host = ""
        #expect(!state.canAddCertificate)
        state.host = TestHost.server
        #expect(state.canAddCertificate)
        state.scheme = .http
        #expect(!state.canAddCertificate)
    }
}
