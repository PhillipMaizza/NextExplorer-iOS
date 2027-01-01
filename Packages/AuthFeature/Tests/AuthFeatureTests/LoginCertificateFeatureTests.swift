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
            $0.destination = .sheet(ClientCertificateFeature.State(origin: origin))
        }
    }

    @Test("Installing closes the sheet, drops the offer and tells the parent")
    func installDelegates() async {
        let store = makeStore(.init(
            prompt: .init(origin: origin, kind: .missing),
            destination: .sheet(ClientCertificateFeature.State(origin: origin, status: .empty))
        ))
        await store.send(.destination(.presented(.sheet(.delegate(.installed(summary)))))) {
            $0.destination = nil
            $0.prompt = nil
            $0.inUse = summary
        }
        await store.receive(.delegate(.installed))
    }

    @Test("Removing clears the certificate in use")
    func removeClears() async {
        let store = makeStore(.init(
            inUse: summary,
            destination: .sheet(ClientCertificateFeature.State(origin: origin, status: .installed(summary)))
        ))
        await store.send(.destination(.presented(.sheet(.delegate(.removed))))) { $0.inUse = nil }
    }

    @Test("Change opens the sheet showing the certificate in use, or loading when there is none")
    func changeShowsTheCertificateInUse() async {
        let installed = makeStore(.init(inUse: summary))
        await installed.send(.changeButtonTapped(origin)) {
            $0.destination = .sheet(ClientCertificateFeature.State(origin: origin, status: .installed(summary)))
        }

        let none = makeStore(.init())
        await none.send(.changeButtonTapped(origin)) {
            $0.destination = .sheet(ClientCertificateFeature.State(origin: origin, status: .loading))
        }
    }

    @Test("Dismissing the sheet keeps the offer and the certificate in use")
    func dismissKeepsState() async {
        let store = makeStore(.init(
            prompt: .init(origin: origin, kind: .missing),
            inUse: summary,
            destination: .sheet(ClientCertificateFeature.State(origin: origin, status: .empty))
        ))
        await store.send(.destination(.dismiss)) { $0.destination = nil }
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
