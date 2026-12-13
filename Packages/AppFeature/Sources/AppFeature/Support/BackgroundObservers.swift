import ComposableArchitecture
import FilesFeature
import TipJarFeature

struct BackgroundObservers: Sendable {
    var tipTransactions: @Sendable () async -> Void
    var uploadNotificationTaps: @Sendable () -> AsyncStream<UploadNotificationTaps.Tap>
    var sceneBecameActive: @Sendable () async -> Void
}

extension BackgroundObservers: DependencyKey {
    static let liveValue = BackgroundObservers(
        tipTransactions: { await TipTransactionObserver.run() },
        uploadNotificationTaps: { UploadNotificationTaps.taps },
        sceneBecameActive: {
            BackgroundUploadEvents.startPeriodicReconnect()
            await BackgroundUploadEvents.sceneDidBecomeActive()
        }
    )

    static let testValue = BackgroundObservers(
        tipTransactions: {},
        uploadNotificationTaps: { AsyncStream { $0.finish() } },
        sceneBecameActive: {}
    )
}

extension DependencyValues {
    var backgroundObservers: BackgroundObservers {
        get { self[BackgroundObservers.self] }
        set { self[BackgroundObservers.self] = newValue }
    }
}
