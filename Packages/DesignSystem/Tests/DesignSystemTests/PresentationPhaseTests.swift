@testable import DesignSystem
import Testing

struct PresentationPhaseTests {
    @Test(arguments: [
        (SplashPhase.flourishing, SplashPhase.ready),
        (.ready, .ready),
        (.settled, .exiting),
        (.exiting, .exiting),
    ])
    func splashMarkReady(from: SplashPhase, to: SplashPhase) {
        var phase = from
        phase.markReady()
        #expect(phase == to)
    }

    @Test(arguments: [
        (SplashPhase.flourishing, SplashPhase.settled),
        (.ready, .exiting),
        (.settled, .settled),
        (.exiting, .exiting)
    ])
    func splashMarkSettled(from: SplashPhase, to: SplashPhase) {
        var phase = from
        phase.markSettled()
        #expect(phase == to)
    }

    @Test
    func selectStepEnterAndLeave() {
        var step = SelectModeStep.browsing
        step.hideTabBar()
        #expect(step == .tabBarHidden)
        step.showIndicators()
        #expect(step == .indicatorsShown)
        step.hideIndicators()
        #expect(step == .tabBarHidden)
        step.hideIndicators()
        #expect(step == .tabBarHidden)
        step.showTabBar()
        #expect(step == .browsing)
    }
}
