import DesignSystem
import SwiftUI

private enum Metrics {
    static let showDelay: Duration = .milliseconds(400)
}

public struct BrowseDelayedSkeleton<Skeleton: View>: View {
    @ViewBuilder let skeleton: () -> Skeleton
    @State private var isShown = false

    public init(@ViewBuilder skeleton: @escaping () -> Skeleton) {
        self.skeleton = skeleton
    }

    public var body: some View {
        ZStack {
            if isShown {
                skeleton()
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .backgroundGradient()
        .task {
            try? await Task.sleep(for: Metrics.showDelay)
            guard !Task.isCancelled else { return }
            withAnimation(DSMotion.contentReveal) { isShown = true }
        }
    }
}

#Preview("Skeleton after the delay") {
    BrowseDelayedSkeleton { BrowseSkeletonView(isGridView: false) }
}
