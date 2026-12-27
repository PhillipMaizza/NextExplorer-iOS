import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
@testable import FilesServerSettings
@testable import FilesSettings
import FilesSupportTestSupport
import Foundation
import Localization
import NetworkClient
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SettingsClientCertificateTests {
    private let serverURL: URL
    private let origin = ClientCertificateOrigin(host: TestHost.server, port: 8443)
    private let user = User.jdoeFixture
    private let summary = ClientCertificateSummary(subject: TestCertificate.subject)

    init() throws {
        serverURL = try #require(URL(string: TestHost.serverWithPortURLString))
    }

    private func state(
        status: ClientCertificateFeature.Status = .empty,
        sheet: ClientCertificateFeature.State? = nil
    ) -> SettingsFeature.State {
        var state = SettingsFeature.State(serverURL: serverURL, user: user)
        state.security.clientCertificateStatus = status
        state.security.clientCertificate = sheet
        return state
    }

    private func makeStore(_ state: SettingsFeature.State) -> TestStoreOf<SettingsFeature> {
        TestStore(initialState: state) { SettingsFeature() }
    }

    @Test
    func theRowLooksTheCertificateUpForThisServersHostAndPort() async {
        let asked = LockIsolated<[ClientCertificateOrigin]>([])
        let store = TestStore(initialState: state(status: .loading)) {
            SettingsFeature()
        } withDependencies: {
            $0.clientCertificateClient.summary = { origin in
                asked.withValue { $0.append(origin) }
                return summary
            }
        }

        await store.send(.security(.appeared))
        await store
            .receive(\.security.clientCertificateStatusLoaded) {
                $0.security.clientCertificateStatus = .installed(summary)
            }

        #expect(asked.value == [origin])
    }

    @Test("The row shows the installed certificate for this server, or None when there is none")
    func theLookupAnswerFillsTheRow() async {
        let store = makeStore(state(status: .loading))

        await store
            .send(.security(.clientCertificateStatusLoaded(summary))) {
                $0.security.clientCertificateStatus = .installed(summary)
            }
        await store
            .send(.security(.clientCertificateStatusLoaded(nil))) { $0.security.clientCertificateStatus = .empty }
    }

    @Test("Tapping the row seeds the sheet with an installed certificate")
    func opensSheetWithInstalledCertificate() async {
        let store = makeStore(state(status: .installed(summary)))

        await store.send(.security(.clientCertificateButtonTapped)) {
            $0.security.clientCertificate = ClientCertificateFeature.State(origin: origin, status: .installed(summary))
        }
    }

    @Test("A certificate error opens the server page with the sheet on top")
    func opensSheetFromAnError() async {
        let store = makeStore(state(status: .empty))

        await store.send(.clientCertificateRequested) {
            $0.pages = [.serverInfo]
            $0.$macCategory.withLock { $0 = .accounts }
        }
        await store.receive(\.macCategorySelected)
        await store.receive(\.security.clientCertificateButtonTapped) {
            $0.security.clientCertificate = ClientCertificateFeature.State(origin: origin, status: .empty)
        }
    }

    @Test("A server certificate that is not trusted opens the server page and checks it")
    func checksTheServerCertificateFromAnError() async {
        let store = makeStore(state(status: .empty))
        store.dependencies.clientCertificateClient.inspectServer = { _ in .trusted }

        await store.send(.serverCertificateRequested) {
            $0.pages = [.serverInfo]
            $0.$macCategory.withLock { $0 = .accounts }
        }
        await store.receive(\.macCategorySelected)
        await store.receive(\.serverInfo.certificate.checkButtonTapped) {
            $0.serverInfo.certificate.phase = .checking
        }
        await store.receive(\.serverInfo.certificate.reviewed) {
            $0.serverInfo.certificate.phase = .trusted
        }
    }

    @Test("Installing and removing in the sheet keep the row in step")
    func delegateUpdatesRow() async {
        let store = makeStore(state(sheet: ClientCertificateFeature.State(origin: origin, status: .empty)))

        await store.send(.security(.clientCertificate(.presented(.delegate(.installed(summary)))))) {
            $0.security.clientCertificateStatus = .installed(summary)
        }
        await store.send(.security(.clientCertificate(.presented(.delegate(.removed))))) {
            $0.security.clientCertificateStatus = .empty
        }
    }

    struct DetailCase: Sendable {
        let status: ClientCertificateFeature.Status
        let expected: String
    }

    private nonisolated static let day: TimeInterval = 24 * 60 * 60
    private nonisolated static let warningWindow: TimeInterval = 14 * day

    private nonisolated static func installed(expiringIn interval: TimeInterval?) -> ClientCertificateFeature.Status {
        .installed(ClientCertificateSummary(
            subject: TestCertificate.subject,
            expiresAt: interval.map { MockDate.date.addingTimeInterval($0) }
        ))
    }

    @Test("The row line is read at draw time against the clock, so it follows the date")
    func theRowLineFollowsTheClock() {
        let expiry = MockDate.date.addingTimeInterval(30 * Self.day)
        var state = state(status: .installed(ClientCertificateSummary(
            subject: TestCertificate.subject,
            expiresAt: expiry
        )))
        let early = withDependencies { $0.date = .constant(MockDate.date) } operation: {
            state.security.clientCertificateDetail
        }
        let late = withDependencies { $0.date = .constant(expiry.addingTimeInterval(-Self.day)) } operation: {
            state.security.clientCertificateDetail
        }
        state.security.clientCertificateStatus = .empty
        let removed = withDependencies { $0.date = .constant(MockDate.date) } operation: {
            state.security.clientCertificateDetail
        }
        #expect(early == TestCertificate.subject)
        #expect(late == L10n.Settings.clientCertificateExpiresSoon)
        #expect(removed == L10n.Settings.clientCertificateNone)
    }

    @Test(
        "The row value reads the certificate name, None, a warning, or nothing while loading",
        arguments: [
            DetailCase(status: .loading, expected: ""),
            DetailCase(status: .empty, expected: L10n.Settings.clientCertificateNone),
            DetailCase(status: installed(expiringIn: nil), expected: TestCertificate.subject),
            DetailCase(status: installed(expiringIn: 90 * day), expected: TestCertificate.subject),
            DetailCase(status: installed(expiringIn: warningWindow + 1), expected: TestCertificate.subject),
            DetailCase(
                status: installed(expiringIn: warningWindow),
                expected: L10n.Settings.clientCertificateExpiresSoon
            ),
            DetailCase(status: installed(expiringIn: 3 * day), expected: L10n.Settings.clientCertificateExpiresSoon),
            DetailCase(status: installed(expiringIn: 1), expected: L10n.Settings.clientCertificateExpiresSoon),
            DetailCase(status: installed(expiringIn: 0), expected: L10n.Settings.clientCertificateExpired),
            DetailCase(status: installed(expiringIn: -day), expected: L10n.Settings.clientCertificateExpired),
        ]
    )
    func rowDetail(_ testCase: DetailCase) {
        #expect(testCase.status.settingsDetail(now: MockDate.date) == testCase.expected)
    }
}
