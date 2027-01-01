import DesignSystem
import SwiftUI

private enum Constants {
    static let duration: Double = 0.3
    static let overscan: CGFloat = 1.1
}

enum LoginCoordinateSpace {
    static let root = "loginRoot"
    static let lockedForm = "loginLockedForm"
}

struct LoginFloodSeedKey: PreferenceKey {
    static let defaultValue: CGRect? = nil

    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) {
        value = value ?? nextValue()
    }
}

struct LoginFloodCircle: View {
    let seed: CGRect
    @State private var scale: CGFloat = 1
    @State private var fill = Color.positiveFill

    var body: some View {
        GeometryReader { proxy in
            Circle()
                .fill(fill)
                .frame(width: seed.height, height: seed.height)
                .scaleEffect(scale, anchor: .center)
                .position(x: seed.midX, y: seed.midY)
                .onAppear {
                    let target = coveringScale(in: proxy.size)
                    withAnimation(.easeOut(duration: Constants.duration)) {
                        scale = target
                        fill = .accent
                    }
                }
        }
        .allowsHitTesting(false)
    }

    private func coveringScale(in size: CGSize) -> CGFloat {
        let corners = [
            CGPoint.zero,
            CGPoint(x: size.width, y: .zero),
            CGPoint(x: .zero, y: size.height),
            CGPoint(x: size.width, y: size.height),
        ]
        let reach = corners
            .map { hypot($0.x - seed.midX, $0.y - seed.midY) }
            .max() ?? .zero
        guard seed.height > 0 else { return 1 }
        return max(1, reach * 2 / seed.height * Constants.overscan)
    }
}

#Preview("Flood") {
    Color.regularCard
        .overlay {
            LoginFloodCircle(seed: CGRect(x: 180, y: 400, width: 200, height: 48))
        }
        .frame(width: 560, height: 800)
}
