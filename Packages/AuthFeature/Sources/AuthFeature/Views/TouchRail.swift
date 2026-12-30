#if os(iOS)
    import DesignSystem
    import SwiftUI

    private enum Constants {
        static let width: CGFloat = .size96
        static let logoSize: CGFloat = .size40
        static let topPadding: CGFloat = .space48
    }

    struct TouchRail<Content: View>: View {
        @ViewBuilder let content: () -> Content

        var body: some View {
            VStack(spacing: .zero) {
                IconKit.logo
                    .resizable()
                    .frame(width: Constants.logoSize, height: Constants.logoSize)
                    .accessibilityHidden(true)
                content()
            }
            .padding(.top, Constants.topPadding)
            .padding(.bottom, .space24)
            .padding(.leading, MacLoginShellMetrics.windowPadding)
            .frame(width: Constants.width)
            .frame(maxHeight: .infinity)
        }
    }

    #Preview("Rail") {
        TouchRail {
            Spacer()
        }
        .frame(height: 600)
        .background(Color.regularChrome)
    }
#endif
