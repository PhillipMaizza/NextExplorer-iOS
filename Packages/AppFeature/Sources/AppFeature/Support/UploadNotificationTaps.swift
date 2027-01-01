import ComposableArchitecture
import Foundation

/// Taps on an "upload finished" notification, from the notification center's delegate to the app's
/// store. Buffered, because a tap that launches the app arrives before the store is listening.
public enum UploadNotificationTaps {
    public struct Tap: Equatable, Sendable {
        public let accountID: String
        public let folder: String

        public init(accountID: String, folder: String) {
            self.accountID = accountID
            self.folder = folder
        }
    }

    private static let channel = AsyncStream<Tap>.makeStream(bufferingPolicy: .bufferingNewest(1))

    public static var taps: AsyncStream<Tap> {
        channel.stream
    }

    static func send(_ tap: Tap) {
        channel.continuation.yield(tap)
    }
}

public extension AppFeature {
    /// A tapped notification's folder, held until the app is signed in to that account.
    struct PendingUploadFolder: Equatable, Sendable {
        let tap: UploadNotificationTaps.Tap
        /// A switch to the tap's account was already asked for, so a second mismatch gives up.
        var hasRequestedSwitch = false
    }
}
