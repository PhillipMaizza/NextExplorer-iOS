import DesignSystem
import SwiftUI

public enum LoadingStage: Equatable, Sendable {
    case waiting(showsSearch: Bool)
    case due

    public static let initial = LoadingStage.waiting(showsSearch: false)

    public func showsSearch(_ isShown: Bool, isLoading: Bool) -> Bool {
        guard isLoading, case let .waiting(wasShown) = self else { return isShown }
        return wasShown
    }
}

private struct LoadingStageTracker: ViewModifier {
    @Binding var stage: LoadingStage
    let isLoading: Bool
    let showsSearch: Bool
    let animation: Animation?

    func body(content: Content) -> some View {
        content
            .onChange(of: isLoading ? nil : showsSearch, initial: true) { _, settled in
                if let settled {
                    stage = .waiting(showsSearch: settled)
                }
            }
            .task(id: isLoading) {
                guard isLoading else { return }
                try? await DSMotion.waitForStep(DSMotion.skeletonGraceDuration)
                guard !Task.isCancelled else { return }
                withAnimation(animation) { stage = .due }
            }
    }
}

public extension View {
    func trackingLoading(
        _ stage: Binding<LoadingStage>,
        isLoading: Bool,
        showsSearch: Bool = false,
        animation: Animation? = DSMotion.contentReveal
    ) -> some View {
        modifier(LoadingStageTracker(
            stage: stage,
            isLoading: isLoading,
            showsSearch: showsSearch,
            animation: animation
        ))
    }
}
