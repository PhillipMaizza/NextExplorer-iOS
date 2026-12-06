import CoreModels
import FilesClient
import Foundation
import NetworkClient

extension BackgroundUploader {
    public func handleEvents(forSession identifier: String, completion: @escaping @Sendable () -> Void) {
        let token = registerEvents(forSession: identifier, completion: completion)
        let directory = directory(of: String(identifier.dropFirst(Self.identifierPrefix.count)))
        liveTasks(of: identifier) { [self] live in
            let hasManifest = Manifest.load(from: directory) != nil
            let isClaimed = Manifest.claimedAt(directory) != nil
            if Self.shouldCompleteEventsImmediately(
                liveTaskCount: live.count,
                hasManifest: hasManifest,
                isClaimed: isClaimed
            ) {
                completeEvents(identifier: identifier, token: token)
            }
        }
    }

    @discardableResult
    func registerEvents(forSession identifier: String, completion: @escaping @Sendable () -> Void) -> UUID {
        let token = UUID()
        let cancelTimer = events.schedule(Self.eventsTimeout) { [self] in
            completeEvents(identifier: identifier, token: token)
        }
        let displaced = lock.withLock {
            eventsRegistrations.updateValue(
                EventsRegistration(token: token, completion: completion, cancelTimer: cancelTimer), forKey: identifier
            )
        }
        if let displaced {
            displaced.cancelTimer()
            events.deliver(displaced.completion)
        }
        return token
    }

    static func shouldCompleteEventsImmediately(liveTaskCount: Int, hasManifest: Bool, isClaimed: Bool) -> Bool {
        liveTaskCount == 0 && (!hasManifest || isClaimed)
    }

    func completeEvents(identifier: String, token: UUID? = nil) {
        let registration = lock.withLock { () -> EventsRegistration? in
            guard let current = eventsRegistrations[identifier],
                  token == nil || current.token == token else { return nil }
            return eventsRegistrations.removeValue(forKey: identifier)
        }
        guard let registration else { return }
        registration.cancelTimer()
        events.deliver(registration.completion)
    }
}

struct EventsRegistration: Sendable {
    let token: UUID
    let completion: @Sendable () -> Void
    let cancelTimer: @Sendable () -> Void
}

struct EventsEnvironment: Sendable {
    var schedule: @Sendable (_ delay: TimeInterval, _ work: @escaping @Sendable () -> Void) -> @Sendable () -> Void
    var deliver: @Sendable (_ work: @escaping @Sendable () -> Void) -> Void

    static let live = EventsEnvironment(
        schedule: { delay, work in
            nonisolated(unsafe) let item = DispatchWorkItem(block: work)
            DispatchQueue.global().asyncAfter(deadline: .now() + delay, execute: item)
            return { item.cancel() }
        },
        deliver: { work in DispatchQueue.main.async(execute: work) }
    )
}
