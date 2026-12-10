@testable import AppFeature
import AuthClient
import AuthFeature
import ComposableArchitecture
import CoreModels
import FilesClient
import FilesFeature
import Foundation
import NetworkClient
import Testing
import TestUtils

@MainActor
protocol RecordedAppSuite {
    var recorder: WipeRecorder { get }
}

extension RecordedAppSuite {
    var credentialsA: SessionCredentials {
        AppFixtures.credentials(AppFixtures.serverA, TestUser.alice)
    }

    var credentialsB: SessionCredentials {
        AppFixtures.credentials(AppFixtures.serverB, TestUser.bob)
    }
}

@MainActor
protocol AccountBoundarySuite: RecordedAppSuite {}

extension AccountBoundarySuite {
    func activeState(_ serverURL: URL, _ user: User) -> AppFeature.State {
        AppFeature.State(destination: .authenticated(AuthenticatedFeature.State(serverURL: serverURL, user: user)))
    }

    func makeStore(
        _ state: AppFeature.State,
        configure: (inout DependencyValues) -> Void = { _ in }
    ) -> TestStore<AppFeature.State, AppFeature.Action> {
        TestStore(initialState: state) {
            AppFeature()
        } withDependencies: {
            recorder.install(into: &$0)
            configure(&$0)
        }
    }
}

@MainActor
protocol AppRoutingSuite: RecordedAppSuite {}

extension AppRoutingSuite {
    func makeStore(
        _ state: AppFeature.State = AppFeature.State(),
        configure: (inout DependencyValues) -> Void = { _ in }
    ) -> TestStore<AppFeature.State, AppFeature.Action> {
        TestStore(initialState: state) {
            AppFeature()
        } withDependencies: {
            recorder.install(into: &$0)
            $0.authClient.lockSessions = { _ in [] }
            configure(&$0)
        }
    }

    func authenticated(_ serverURL: URL, _ user: User) -> AppFeature.State {
        AppFeature.State(destination: .authenticated(AuthenticatedFeature.State(serverURL: serverURL, user: user)))
    }
}
