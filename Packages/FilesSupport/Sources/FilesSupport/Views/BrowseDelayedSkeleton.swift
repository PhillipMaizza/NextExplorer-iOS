import DesignSystem
import SwiftUI

public struct BrowseDelayedSkeleton<Skeleton: View>: View {
    @ViewBuilder let skeleton: () -> Skeleton
    @State private var stage = LoadingStage.initial

    public init(@ViewBuilder skeleton: @escaping () -> Skeleton) {
        self.skeleton = skeleton
    }

    public var body: some View {
        ZStack {
            if stage == .due {
                skeleton()
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .backgroundGradient()
        .trackingLoading($stage, isLoading: true)
    }
}

#Preview("Skeleton after the delay") {
    BrowseDelayedSkeleton { BrowseSkeletonView(isGridView: false) }
}
