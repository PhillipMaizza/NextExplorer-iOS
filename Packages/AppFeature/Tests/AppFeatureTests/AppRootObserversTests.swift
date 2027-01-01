@testable import AppFeature
import AuthClient
import ComposableArchitecture
import CoreModels
import FilesFeature
import FilesSettings
import Foundation
import SwiftUI
import Testing
import TestUtils
import TipJarFeature

extension AppSuites {
    @MainActor
    @Suite("App root observers and splash", .isolatedDependencies)
    struct AppRootObserversTests: AppRoutingSuite {
        let recorder = WipeRecorder()

        @Test("Launching starts the tip transaction observer and routes upload notification taps")
        func launchStartsTheBackgroundObservers() async {
            let tipObserverStarts = LockIsolated(0)
            let taps = AsyncStream<UploadNotificationTaps.Tap>.makeStream()
            let tap = UploadNotificationTaps.Tap(accountID: AppFixtures.accountA, folder: TestPath.filesDocuments)
            let store = makeStore {
                $0.authClient.restoreSession = { nil }
                $0.backgroundObservers = BackgroundObservers(
                    tipTransactions: { tipObserverStarts.withValue { $0 += 1 } },
                    uploadNotificationTaps: { taps.stream },
                    sceneBecameActive: {}
                )
            }

            await store.send(.onAppear)
            await store.receive(\.sessionRestoreResponse) {
                $0.destination = .unauthenticated(.init())
            }
            await store.receive(\.accountsRefreshed)
            taps.continuation.yield(tap)
            taps.continuation.finish()
            await store.receive(\.uploadNotificationButtonTapped, tap) {
                $0.pendingUploadFolder = AppFeature.PendingUploadFolder(tap: tap)
            }
            await store.finish()

            #expect(tipObserverStarts.value == 1)
        }

        @Test("The splash covers the screen, commits to its exit, then is gone")
        func splashPhasesFollowTheSplash() async {
            let store = makeStore()
            #expect(store.state.splashPhase == .covering)

            await store.send(.splashExitStarted) { $0.splashPhase = .exiting }
            await store.send(.splashFinished) {
                $0.splashPhase = .gone
                $0.$hasSeenSplash.withLock { $0 = true }
            }
        }

        @Test("Once the splash has played, the next launch starts without it")
        func splashIsSkippedAfterTheFirstLaunch() {
            let state = AppFeature.State()
            #expect(state.splashPhase == .covering)
            state.$hasSeenSplash.withLock { $0 = true }

            #expect(AppFeature.State().splashPhase == .gone)
        }

        @Test(
            "The privacy cover shows only on iPhone and iPad, outside the active phase, with a sign in policy",
            arguments: [ScenePhase.active, .inactive, .background]
        )
        func privacyCoverFollowsTheScenePhase(scenePhase: ScenePhase) {
            let state = AppFeature.State(destination: .authenticated(AuthenticatedFeature.State(
                serverURL: AppFixtures.serverA,
                user: AppFixtures.userA
            )))
            #expect(!state.coversScreen(in: scenePhase), "no account asks for a sign in")

            let policy = AccountSummary(
                {
                    var credentials = AppFixtures.credentials(AppFixtures.serverA, TestUser.alice)
                    credentials.requireSignIn = RequireSignIn(lockAfter: .oneMinute)
                    return credentials
                }(),
                isActive: true
            )
            state.$accounts.withLock { $0 = [policy] }
            #if os(iOS)
                #expect(state.coversScreen(in: scenePhase) == (scenePhase != .active))
            #else
                #expect(!state.coversScreen(in: scenePhase))
            #endif
        }

        @Test("Only the active scene phase reconnects pending share uploads", arguments: [
            (ScenePhase.active, 1), (.inactive, 0), (.background, 0),
        ])
        func scenePhaseReconnectsOnlyWhenActive(scenePhase: ScenePhase, reconnects: Int) async {
            let reconnectCount = LockIsolated(0)
            let store = makeStore {
                $0.backgroundObservers.sceneBecameActive = { reconnectCount.withValue { $0 += 1 } }
            }

            await store.send(.scenePhaseChanged(scenePhase))
            await store.finish()

            #expect(reconnectCount.value == reconnects)
        }

        @Test("The tip jar request from the About window reaches the open session and brings the window forward")
        func tipJarRequestRoutesBySession() async {
            let windowsBroughtForward = LockIsolated(0)
            let store = makeStore(authenticated(AppFixtures.serverA, AppFixtures.userA)) {
                $0.mainWindow.activateAndBringForward = { windowsBroughtForward.withValue { $0 += 1 } }
            }

            await store.send(.tipJarRequested)
            await store.receive(\.destination.authenticated.mainTab.settings.tipJarButtonTapped) {
                var opened = AuthenticatedFeature.State(serverURL: AppFixtures.serverA, user: AppFixtures.userA)
                opened.mainTab.settings.tipJar = TipJarFeature.State()
                $0.destination = .authenticated(opened)
            }
            await store.finish()

            #expect(windowsBroughtForward.value == 1)
        }
    }
}
