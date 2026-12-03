@testable import AppFeature
import Testing

@Suite("SplashPhase")
struct SplashPhaseTests {
    @Test("Which phases cover the screen and mount the app", arguments: [
        (SplashPhase.covering, true, false),
        (.exiting, true, true),
        (.gone, false, true),
    ])
    func presentation(phase: SplashPhase, isPresented: Bool, mounts: Bool) {
        #expect(phase.isPresented == isPresented)
        #expect(phase.shouldMountAuthenticatedTree == mounts)
    }
}
