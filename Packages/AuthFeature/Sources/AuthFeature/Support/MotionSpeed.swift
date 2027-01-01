import ComposableArchitecture
import DesignSystem

private enum MotionSpeedKey: DependencyKey {
    static let liveValue: @Sendable () async -> Double = { await MainActor.run { DSMotion.speed } }
    static let testValue: @Sendable () async -> Double = { 1 }
}

extension DependencyValues {
    var motionSpeed: @Sendable () async -> Double {
        get { self[MotionSpeedKey.self] }
        set { self[MotionSpeedKey.self] = newValue }
    }
}

extension Clock<Duration> {
    func waitForStep(_ duration: Duration, speed: @Sendable () async -> Double) async throws {
        try await sleep(for: duration * (1 / speed()))
    }
}
