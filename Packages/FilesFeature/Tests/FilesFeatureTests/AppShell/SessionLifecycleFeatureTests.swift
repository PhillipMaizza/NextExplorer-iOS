import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import FilesSupport
import Foundation
import NetworkClient
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SessionLifecycleFeatureTests {
    private let serverURL = URL(string: "https://files.example.com:8443")!

    private func makeStore(
        serverURL: URL? = nil,
        now: LockIsolated<Date> = LockIsolated(MockDate.date),
        connectivity: ConnectivityClient = ConnectivityClient(
            isOnline: { true },
            events: { AsyncStream { $0.finish() } }
        ),
        configure: (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<SessionLifecycleFeature> {
        TestStore(initialState: SessionLifecycleFeature.State(serverURL: serverURL ?? self.serverURL)) {
            SessionLifecycleFeature()
        } withDependencies: {
            $0.date = DateGenerator { now.value }
            $0.connectivity = connectivity
            $0.clientCertificateClient.summary = { _ in nil }
            configure(&$0)
        }
    }

    @Test("The first activation only records its time")
    func firstActivationOnlyRecordsTheTime() async {
        let store = makeStore()

        await store.send(.sceneBecameActive) { $0.lastActiveSync = MockDate.date }
    }

    @Test("An activation after the pause reports it and moves the recorded time")
    func laterActivationReportsAndMovesTheTime() async {
        let now = LockIsolated(MockDate.date)
        let store = makeStore(now: now)
        await store.send(.sceneBecameActive) { $0.lastActiveSync = MockDate.date }

        let later = MockDate.date.addingTimeInterval(SessionLifecycleFeature.macActiveSyncInterval)
        now.setValue(later)
        await store.send(.sceneBecameActive) { $0.lastActiveSync = later }
        await store.receive(\.delegate.becameActive)
    }

    #if os(macOS)
        @Test("A Mac activation inside the pause reports nothing and keeps the recorded time")
        func macActivationInsideThePauseIsDropped() async {
            let now = LockIsolated(MockDate.date)
            let store = makeStore(now: now)
            await store.send(.sceneBecameActive) { $0.lastActiveSync = MockDate.date }

            now.setValue(MockDate.date.addingTimeInterval(SessionLifecycleFeature.macActiveSyncInterval - 1))
            await store.send(.sceneBecameActive)
        }
    #endif

    @Test("Starting looks up the certificate for the server host and port")
    func startingLooksUpTheCertificate() async {
        let asked = LockIsolated<[ClientCertificateOrigin]>([])
        let store = makeStore {
            $0.clientCertificateClient.summary = { origin in
                asked.withValue { $0.append(origin) }
                return nil
            }
        }

        await store.send(.task)
        await store.finish()

        #expect(asked.value == [ClientCertificateOrigin(host: "files.example.com", port: 8443)])
    }

    @Test("A server address without a host looks nothing up")
    func addressWithoutHostLooksNothingUp() async {
        let asked = LockIsolated(0)
        let store = makeStore(serverURL: URL(fileURLWithPath: "/")) {
            $0.clientCertificateClient.summary = { _ in
                asked.withValue { $0 += 1 }
                return nil
            }
        }

        await store.send(.task)
        await store.finish()

        #expect(asked.value == 0)
    }

    @Test("Only a return from offline reports the connection back")
    func onlyAReturnFromOfflineIsReported() async {
        let (events, feed) = AsyncStream<Bool>.makeStream()
        let store = makeStore(connectivity: ConnectivityClient(isOnline: { true }, events: { events }))

        await store.send(.task)
        feed.yield(true)
        await store.receive(\.connectivityChanged)
        feed.yield(false)
        await store.receive(\.connectivityChanged) { $0.network = .disconnected }
        feed.yield(false)
        await store.receive(\.connectivityChanged)
        feed.yield(true)
        await store.receive(\.connectivityChanged) { $0.network = .connected }
        await store.receive(\.delegate.connectivityRestored)
        feed.yield(true)
        await store.receive(\.connectivityChanged)
        feed.yield(false)
        await store.receive(\.connectivityChanged) { $0.network = .disconnected }
        feed.yield(true)
        await store.receive(\.connectivityChanged) { $0.network = .connected }
        await store.receive(\.delegate.connectivityRestored)
        feed.finish()
        await store.finish()
    }

    @Test("Launching offline records the disconnected network so the offline guide shows")
    func launchingOfflineRecordsTheDisconnectedNetwork() async {
        let store = makeStore(connectivity: ConnectivityClient(isOnline: { false }, events: {
            AsyncStream {
                $0.yield(false)
                $0.finish()
            }
        }))

        await store.send(.task)
        await store.receive(\.connectivityChanged) { $0.network = .disconnected }
        await store.finish()
    }

    @Test("A second start replaces the first connection watch")
    func secondStartReplacesTheFirstWatch() async {
        let (first, feedFirst) = AsyncStream<Bool>.makeStream()
        let (second, feedSecond) = AsyncStream<Bool>.makeStream()
        let streams = LockIsolated([first, second])
        let store = makeStore(connectivity: ConnectivityClient(isOnline: { true }, events: {
            streams.withValue { $0.removeFirst() }
        }))

        await store.send(.task)
        await store.send(.task)
        feedFirst.yield(false)
        feedFirst.yield(true)
        feedSecond.yield(false)
        await store.receive(\.connectivityChanged) { $0.network = .disconnected }
        feedSecond.yield(true)
        await store.receive(\.connectivityChanged) { $0.network = .connected }
        await store.receive(\.delegate.connectivityRestored)
        feedFirst.finish()
        feedSecond.finish()
        await store.finish()
    }
}
