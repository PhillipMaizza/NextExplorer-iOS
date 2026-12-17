#if os(iOS)
    import DesignSystem
    import SwiftUI

    private enum Constants {
        static let topTint = 0.2
    }

    struct LoginBandPage<Header: View, Content: View>: View {
        var surface = Color.regularCard
        @ViewBuilder let header: () -> Header
        @ViewBuilder let content: () -> Content

        var body: some View {
            VStack(spacing: -.radiusLarge) {
                header()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, .space24)
                    .padding(.top, .space8)
                    .padding(.bottom, .space24 + .radiusLarge)
                    .background {
                        LinearGradient(
                            colors: [Color.accent.mix(with: .white, by: Constants.topTint), .accent],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .ignoresSafeArea(edges: .top)
                    }
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                content()
                    .background(surface)
                    .mask {
                        UnevenRoundedRectangle(
                            topLeadingRadius: .radiusLarge,
                            topTrailingRadius: .radiusLarge,
                            style: .continuous
                        )
                        .ignoresSafeArea(edges: .bottom)
                    }
            }
            .background(surface.ignoresSafeArea())
        }
    }

    struct LoginBandTitle: View {
        let title: String
        let message: String?

        var body: some View {
            VStack(alignment: .leading, spacing: .space8) {
                Text(title)
                    .type(.headline2, style: .custom(.onAccent))
                    .accessibilityAddTraits(.isHeader)
                if let message {
                    Text(message)
                        .type(.body2(.regular), style: .custom(.onAccent))
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    #Preview("Band") {
        LoginBandPage {
            Text(verbatim: "Header").type(.headline2, style: .custom(.onAccent))
        } content: {
            Color.regularCard
        }
    }
#endif
