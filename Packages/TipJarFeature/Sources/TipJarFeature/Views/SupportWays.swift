import DesignSystem
import Localization
import StoreKit
import SwiftUI

private enum Constants {
    static let repository = URL(string: "https://github.com/PhillipMaizza/NextExplorer-iOS")!
    static let rowHeight: CGFloat = .size48
}

struct SupportWays: View {
    let reportURL: URL
    @Environment(\.openURL) private var openURL
    @Environment(\.requestReview) private var requestReview
    @Environment(\.isRegularLayout) private var isRegularLayout

    var body: some View {
        VStack(alignment: .leading, spacing: .space8) {
            Text(L10n.TipJar.freeWays)
                .type(.body3(.semibold), style: .secondary)
                .padding(.horizontal, .space4)
            VStack(spacing: .zero) {
                row(L10n.Settings.rowRateApp, icon: IconKit.star) { requestReview() }
                Divider()
                row(L10n.TipJar.starOnGitHub, icon: IconKit.kindCode) { openURL(Constants.repository) }
                Divider()
                row(L10n.TipJar.reportProblem, icon: IconKit.chat) { openURL(reportURL) }
            }
            .padding(.horizontal, .space16)
            .background(
                isRegularLayout ? Color.regularRow : Color.backgroundSecondary,
                in: RoundedRectangle(cornerRadius: .radiusCard, style: .continuous)
            )
        }
    }

    private func row(_ title: String, icon: Image, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: .space12) {
                icon.iconFrame(.size20).foregroundStyle(Color.secondaryDS)
                Text(title).type(.body2(.regular), style: .primaryOnSurface)
                Spacer(minLength: .space8)
                IconKit.externalLink.iconFrame(.size16).foregroundStyle(Color.secondaryDS)
            }
            .frame(minHeight: Constants.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(DSPressableButtonStyle())
    }
}

#Preview {
    SupportWays(reportURL: URL(fileURLWithPath: "/"))
        .padding()
}
