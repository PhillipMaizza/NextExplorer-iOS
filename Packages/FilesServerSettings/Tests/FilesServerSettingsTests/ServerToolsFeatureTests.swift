import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesServerSettings
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct ServerToolsFeatureTests {
    private let tools = [
        ServerCapability(name: "ffmpeg", isAvailable: true, version: "7.1", installPackage: "ffmpeg"),
        ServerCapability(name: "rsync", isAvailable: false, isUsed: false),
    ]
    private let ripgrep = ServerCapability(name: "ripgrep", isAvailable: false, installPackage: "ripgrep")
    private let archive = ServerCapability(
        name: "7-Zip", isAvailable: true, version: "24.08", missingFormats: [TestKind.rar, TestKind.sevenZip]
    )

    @Test
    func theToolsLoadOnceAndStayOnTheNextAppearance() async {
        let tools = tools
        let calls = LockIsolated(0)
        let store = TestStore(initialState: ServerToolsFeature.State(serverURL: SettingsTestSupport.serverURL)) {
            ServerToolsFeature()
        } withDependencies: {
            $0.filesClient.fetchCapabilities = { _ in
                calls.withValue { $0 += 1 }
                return tools
            }
        }

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.loadResponse) {
            $0.tools = tools
            $0.phase = .loaded
        }
        await store.send(.onAppear)

        #expect(calls.value == 1)
    }

    @Test
    func aFailedLoadShowsTheErrorAndReloadsOnTheNextAppearance() async {
        let tools = tools
        let attempts = LockIsolated(0)
        let store = TestStore(initialState: ServerToolsFeature.State(serverURL: SettingsTestSupport.serverURL)) {
            ServerToolsFeature()
        } withDependencies: {
            $0.filesClient.fetchCapabilities = { _ in
                let attempt = attempts.withValue { value -> Int in
                    value += 1
                    return value
                }
                if attempt == 1 {
                    throw FilesClientError.forbidden(message: nil)
                }
                return tools
            }
        }

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.loadResponse) {
            $0.phase = .failed(FilesClientError.forbidden(message: nil).userMessage, reason: .noAccess)
        }
        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.loadResponse) {
            $0.tools = tools
            $0.phase = .loaded
        }
    }

    @Test
    func theToolsListMissingFirstThenInstalledThenNotUsedEachByName() async {
        let unsorted = [tools[1], tools[0], ripgrep, archive]
        let store = TestStore(initialState: ServerToolsFeature.State(serverURL: SettingsTestSupport.serverURL)) {
            ServerToolsFeature()
        } withDependencies: {
            $0.filesClient.fetchCapabilities = { _ in unsorted }
        }

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.loadResponse) {
            $0.tools = [ripgrep, archive, tools[0], tools[1]]
            $0.phase = .loaded
        }
    }

    @Test(arguments: [(FilesClientError.forbidden(message: nil), true), (FilesClientError.offline, false)])
    func onlyARefusedLoadSaysTheToolsAreForAdministrators(error: FilesClientError, isUnavailable: Bool) async {
        let store = TestStore(initialState: ServerToolsFeature.State(serverURL: SettingsTestSupport.serverURL)) {
            ServerToolsFeature()
        } withDependencies: {
            $0.filesClient.fetchCapabilities = { _ in throw error }
        }

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.loadResponse) {
            $0.phase = .failed(error.userMessage, reason: error.loadFailure)
        }
        #expect(store.state.isUnavailable == isUnavailable)
    }
}
