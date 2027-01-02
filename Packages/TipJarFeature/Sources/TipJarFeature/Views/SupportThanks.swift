import DesignSystem
import Localization
import SwiftUI

struct SupportThanks: View {
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: .space16) {
            SupportHeart(size: .size72)
            VStack(spacing: .space8) {
                Text(L10n.TipJar.thanksTitle).type(.headline3, style: .primaryOnSurface)
                    .accessibilityAddTraits(.isHeader)
                Text(L10n.TipJar.thanksMessage).type(.body2(.regular), style: .secondary)
            }
            SupporterMark()
            Text(L10n.TipJar.supporterHint).type(.body3(.regular), style: .secondary)
            Button(L10n.Common.done, action: onDone)
                .buttonStyle(.ds(.primary, width: .full))
                .padding(.top, .space8)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .announcesError(L10n.TipJar.thanksTitle)
    }
}

struct SupportHeart: View {
    let size: CGFloat

    var body: some View {
        IconKit.heartFill
            .iconFrame(size / 2)
            .foregroundStyle(Color.accentText)
            .frame(width: size, height: size)
            .background(
                Color.accent.opacity(.opacityWash),
                in: RoundedRectangle(cornerRadius: size / 4, style: .continuous)
            )
            .accessibilityHidden(true)
    }
}

#Preview {
    SupportThanks {}
        .padding()
}
