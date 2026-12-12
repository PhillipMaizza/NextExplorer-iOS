import AuthClient
@testable import AuthFeature
import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import Foundation
import NetworkClient
import Testing
import TestUtils

@MainActor
@Suite("LoginCertificateFeature", .isolatedDependencies)
struct LoginCertificateFeatureTests: LoginClientCertificateSupport {
    private func makeStore(
        _ state: LoginCertificateFeature.State,
        certificates: [ClientCertificateOrigin: ClientCertificateSummary] = [:]
    ) -> TestStoreOf<LoginCertificateFeature> {
        TestStore(initialState: state) {
            LoginCertificateFeature()
        } withDependencies: {
            $0.clientCertificateClient = .inMemory(certificates)
        }
    }

    @Test("The button opens the sheet for the offered origin and does nothing without an offer")
    func buttonNeedsAnOffer() async {
        let empty = makeStore(.init())
        await empty.send(.buttonTapped)

        let offered = makeStore(.init(prompt: .init(origin: origin, kind: .rejected)))
        await offered.send(.buttonTapped) {
            $0.sheet = ClientCertificateFeature.State(origin: origin)
        }
    }

    @Test("A loaded certificate replaces the one in use")
    func loadedReplaces() async {
        let store = makeStore(.init())
        await store.send(.inUseLoaded(summary)) { $0.inUse = summary }
        await store.send(.inUseLoaded(nil)) { $0.inUse = nil }
    }

    @Test("Installing closes the sheet, drops the offer and tells the parent")
    func installDelegates() async {
        let store = makeStore(.init(
            prompt: .init(origin: origin, kind: .missing),
            sheet: ClientCertificateFeature.State(origin: origin, status: .empty)
        ))
        await store.send(.sheet(.presented(.delegate(.installed(summary))))) {
            $0.sheet = nil
            $0.prompt = nil
            $0.inUse = summary
        }
        await store.receive(.delegate(.installed))
    }

    @Test("Removing clears the certificate in use")
    func removeClears() async {
        let store = makeStore(.init(
            inUse: summary,
            sheet: ClientCertificateFeature.State(origin: origin, status: .installed(summary))
        ))
        await store.send(.sheet(.presented(.delegate(.removed)))) { $0.inUse = nil }
    }

    @Test("Change opens the sheet showing the certificate in use, or loading when there is none")
    func changeShowsTheCertificateInUse() async {
        let installed = makeStore(.init(inUse: summary))
        await installed.send(.changeButtonTapped(origin)) {
            $0.sheet = ClientCertificateFeature.State(origin: origin, status: .installed(summary))
        }

        let none = makeStore(.init())
        await none.send(.changeButtonTapped(origin)) {
            $0.sheet = ClientCertificateFeature.State(origin: origin, status: .loading)
        }
    }

    @Test("Dismissing the sheet keeps the offer and the certificate in use")
    func dismissKeepsState() async {
        let store = makeStore(.init(
            prompt: .init(origin: origin, kind: .missing),
            inUse: summary,
            sheet: ClientCertificateFeature.State(origin: origin, status: .empty)
        ))
        await store.send(.sheet(.dismiss)) { $0.sheet = nil }
    }

    @Test("A lookup reports the certificate installed for the origin when it differs from the one shown")
    func lookUpReportsTheInstalledCertificate() async {
        let store = makeStore(.init(), certificates: [origin: summary])
        await store.send(.lookUpRequested(origin))
        await store.receive(\.inUseLoaded) { $0.inUse = summary }
    }

    @Test("A lookup that finds what is already shown stays quiet")
    func lookUpWithNoChangeStaysQuiet() async {
        let store = makeStore(.init(inUse: summary), certificates: [origin: summary])
        await store.send(.lookUpRequested(origin))
    }

    @Test("A lookup that finds no certificate clears the one shown")
    func lookUpWithNoCertificateClears() async {
        let store = makeStore(.init(inUse: summary))
        await store.send(.lookUpRequested(origin))
        await store.receive(\.inUseLoaded) { $0.inUse = nil }
    }

    @Test("An address with no origin stops a lookup still running for the one before")
    func missingOriginCancelsTheRunningLookup() async {
        let gate = AsyncGate()
        let found = summary
        let store = TestStore(initialState: LoginCertificateFeature.State()) {
            LoginCertificateFeature()
        } withDependencies: {
            $0.clientCertificateClient.summary = { _ in
                try? await gate.wait()
                return found
            }
        }
        await store.send(.lookUpRequested(origin))
        await store.send(.lookUpRequested(nil))
        gate.open()
        await store.finish()
    }
}
