@testable import DesignSystem
import SwiftUI
import Testing

@Suite("DSShakeEffect")
struct ShakeEffectTests {
    // `ProjectionTransform.m31`/`m32` hold the affine translation (tx/ty) components:
    // there's no `.tx`/`.ty` accessor directly on `ProjectionTransform`.

    @Test("animatableData of 1 completes a whole number of oscillations back to zero translation")
    func fullCycleReturnsToRest() {
        // sin(1 * pi * numberOfShakes) is 0 whenever numberOfShakes is an integer, so a
        // full burst should always end back at zero translation regardless of shake count.
        let effect = DSShakeEffect(travelDistance: 16, numberOfShakes: 3, animatableData: 1)
        let transform = effect.effectValue(size: CGSize(width: 100, height: 40))
        #expect(abs(transform.m31) < 0.0001)
    }
}
