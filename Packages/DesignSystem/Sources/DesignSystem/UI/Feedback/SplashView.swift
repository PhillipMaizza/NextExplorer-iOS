import SwiftUI

private enum Constants {
    static let logoSize: CGFloat = 160

    static let hold: Double = 0.12
    static let spinDuration: Double = 0.68

    static let shineBandWidth: CGFloat = 80
    static let shineDuration: Double = 1.25
    static let shineOpacity: Double = 0.85

    static let flapStep: Double = 0.15
    static let partDuration: Double = 0.5

    /// Hard cap: however slow (or stuck) the app's readiness check is, the splash never holds
    /// the screen longer than this before clearing itself.
    static let maxOnScreen: Double = 10
}

/// The launch splash. Picks up where `LaunchScreen.storyboard` leaves off: the app mark
/// still on the launch gradient: twirls it once in 3D, sweeps a shine across it, then (once
/// `isReady`) gives it two quick butterfly flaps and opens the wings apart, sliding them off
/// while the gradient fades to reveal whatever is behind. `onFinished` fires when it clears.
///
/// Minimum on screen time is the flourish length (~2s) even when `isReady` is already true;
/// maximum is `Constants.maxOnScreen`, after which it clears regardless.
public struct SplashView: View {
    private let isReady: Bool
    private let timeScale: Double
    private let onExitStarted: () -> Void
    private let onFinished: () -> Void

    /// `onExitStarted` fires the instant the splash commits to leaving, while it still fully
    /// covers the screen: the moment for the caller to mount whatever is behind it, so the
    /// wing opening reveal uncovers real content rather than a blank frame. `onFinished`
    /// fires once it has cleared. `timeScale` scales the flourish and the exit (0 runs them
    /// instantly, for UI tests); the safety net keeps real time.
    public init(
        isReady: Bool,
        timeScale: Double = 1,
        onExitStarted: @escaping () -> Void = {},
        onFinished: @escaping () -> Void
    ) {
        self.isReady = isReady
        self.timeScale = timeScale
        self.onExitStarted = onExitStarted
        self.onFinished = onFinished
    }

    @State private var spin: Double = 0
    @State private var flap: Double = 0
    @State private var part: Double = 0
    @State private var shine: CGFloat = -1
    @State private var fade: Double = 1

    /// `@State` mirrors so the exit trigger only ever reads live values: a captured `isReady`
    /// inside `.task` goes stale and would strand the splash on screen.
    @State private var phase = SplashPhase.flourishing

    public var body: some View {
        ZStack {
            Color.clear
            mark
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Centered on the full screen, like the launch storyboard's mark. Safe areas differ
        // between the two (iPhone Duo's vertical bar only appears once the app is up), so
        // centering in either one makes the mark jump at the handoff.
        .ignoresSafeArea()
        .backgroundGradient()
        .opacity(fade)
        .task { await run() }
        .onAppear {
            if isReady {
                advance { $0.markReady() }
            }
        }
        .onChange(of: isReady) {
            _, new in if new {
                advance { $0.markReady() }
            }
        }
    }

    private var mark: some View {
        DSLogoMark(spin: spin, flap: flap, part: part, size: Constants.logoSize)
            .overlay {
                LinearGradient(
                    colors: [.clear, .white.opacity(Constants.shineOpacity), .clear],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: Constants.shineBandWidth)
                .offset(x: shine * (Constants.logoSize + Constants.shineBandWidth))
                .frame(width: Constants.logoSize, height: Constants.logoSize)
                .mask { DSLogoMark(spin: spin, size: Constants.logoSize) }
                .blendMode(.plusLighter)
                .allowsHitTesting(false)
            }
    }

    private func run() async {
        await pause(Constants.hold)

        if !DSMotion.isReduceMotionEnabled {
            withAnimation(DSMotion.splashStep(duration: Constants.spinDuration)) { spin = 1 }
            await pause(Constants.spinDuration)

            withAnimation(DSMotion.splashStep(duration: Constants.shineDuration)) { shine = 1 }
            await pause(Constants.shineDuration)
        }

        advance { $0.markSettled() }

        // Safety net: clear no matter what.
        try? await Task.sleep(for: .seconds(Constants.maxOnScreen))
        if phase != .exiting {
            onFinished()
        }
    }

    /// Waits a step of the flourish or exit, scaled by `timeScale`.
    private func pause(_ seconds: Double) async {
        guard timeScale > 0 else { return }
        try? await Task.sleep(for: .seconds(seconds * timeScale))
    }

    private func advance(_ change: (inout SplashPhase) -> Void) {
        let before = phase
        change(&phase)
        if before != .exiting, phase == .exiting {
            startExit()
        }
    }

    private func startExit() {
        onExitStarted()

        Task { @MainActor in
            let isStill = DSMotion.isReduceMotionEnabled
            if !isStill {
                withAnimation(DSMotion.splashStep(duration: Constants.flapStep)) { flap = 0.8 }
                await pause(Constants.flapStep)
                withAnimation(DSMotion.splashStep(duration: Constants.flapStep)) { flap = -0.45 }
                await pause(Constants.flapStep)
                withAnimation(DSMotion.splashStep(duration: Constants.flapStep)) { flap = 0 }
            }

            withAnimation(DSMotion.splashExit(duration: Constants.partDuration)) {
                part = isStill ? 0 : 1
                fade = 0
            }
            await pause(Constants.partDuration)
            onFinished()
        }
    }
}

#Preview("Flourishing") {
    SplashView(isReady: false, onFinished: {})
}

#Preview("Ready: butterfly opens") {
    ZStack {
        Color.clear.backgroundGradient().ignoresSafeArea()
        SplashView(isReady: true, onFinished: {})
    }
}

enum SplashPhase {
    case flourishing
    case ready
    case settled
    case exiting

    mutating func markReady() {
        switch self {
        case .flourishing: self = .ready
        case .settled: self = .exiting
        case .ready, .exiting: break
        }
    }

    mutating func markSettled() {
        switch self {
        case .flourishing: self = .settled
        case .ready: self = .exiting
        case .settled, .exiting: break
        }
    }
}
