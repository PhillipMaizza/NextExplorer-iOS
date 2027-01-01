#if os(macOS)
    import AppKit
    import ComposableArchitecture
    import UserNotifications

    @DependencyClient
    public struct TransferNotificationClient: Sendable {
        public let requestAuthorization: @MainActor @Sendable () -> Void
        public let post: @MainActor @Sendable (_ title: String, _ body: String) -> Void
    }

    extension TransferNotificationClient: DependencyKey {
        public static let liveValue = TransferNotificationClient(
            requestAuthorization: {
                UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { @Sendable _, _ in }
            },
            post: { title, body in
                guard !NSApp.isActive else { return }
                let content = UNMutableNotificationContent()
                content.title = title
                content.body = body
                content.sound = .default
                let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
                UNUserNotificationCenter.current().add(request)
            }
        )
    }

    public extension TransferNotificationClient {
        static let testValue = TransferNotificationClient(requestAuthorization: {}, post: { _, _ in })
    }

    public extension DependencyValues {
        var transferNotifications: TransferNotificationClient {
            get { self[TransferNotificationClient.self] }
            set { self[TransferNotificationClient.self] = newValue }
        }
    }
#endif
