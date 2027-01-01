#if os(macOS)
    import ComposableArchitecture
    import FilesSupport
    import FilesTransfers
    import Foundation
    import Localization

    extension MainTabFeature {
        static func didStart(old: Int, new: Int) -> Bool {
            old == 0 && new > 0
        }

        static func didDrain(old: Int, new: Int) -> Bool {
            old > 0 && new == 0
        }

        func uploadsNotification(_ state: State, old: Int, new: Int) -> Effect<Action> {
            let notifications = transferNotifications
            let started = Self.didStart(old: old, new: new)
            let drained = Self.didDrain(old: old, new: new)
                && state.uploads.completedCount + state.uploads.failedCount > 0
            let title = state.uploads.failedCount > 0
                ? TransferFailureText.uploads(state.uploads.failedCount)
                : L10n.Uploads.notifyDone
            let body = L10n.Uploads.notifyBody(state.uploads.completedCount)
            return .run { _ in
                await Self.notify(notifications, started: started, drained: drained, title: title, body: body)
            }
        }

        func downloadsNotification(_ state: State, old: Int, new: Int) -> Effect<Action> {
            let notifications = transferNotifications
            let queue = state.downloadQueue
            let started = Self.didStart(old: old, new: new)
            let drained = Self.didDrain(old: old, new: new) && queue.completedCount + queue.failedCount > 0
            let title = queue.failedCount > 0
                ? TransferFailureText.downloads(queue.failedCount)
                : L10n.DownloadQueue
                    .notifyDone
            let body: String = if let lastSavedURL = queue.lastSavedURL {
                TransfersFeature.macSavedMessage(count: queue.completedCount, lastSavedURL: lastSavedURL)
            } else {
                queue.completedCount == 1
                    ? L10n.DownloadQueue.savedOne
                    : L10n.DownloadQueue.savedMany(queue.completedCount)
            }
            return .run { _ in
                await Self.notify(notifications, started: started, drained: drained, title: title, body: body)
            }
        }

        @MainActor
        private static func notify(
            _ notifications: TransferNotificationClient,
            started: Bool,
            drained: Bool,
            title: String,
            body: String
        ) {
            if started {
                notifications.requestAuthorization()
            }
            if drained {
                notifications.post(title, body)
            }
        }
    }
#endif
