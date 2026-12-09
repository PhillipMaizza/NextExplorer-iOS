import DesignSystem
import Localization
import SwiftUI

private enum Metrics {
    static let tileSize: CGFloat = .size56
}

struct SearchInspectorPlaceholder: View {
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: .zero) {
            HStack {
                Spacer(minLength: .zero)
                DSCloseButton(style: .inspector, action: onClose)
            }
            Spacer(minLength: .zero)
            VStack(spacing: .space12) {
                EmptyGuideTile(icon: IconKit.search, size: Metrics.tileSize)
                Text(L10n.Browse.searchInspectorTitle)
                    .type(.label3, style: .primaryOnSurface)
                Text(L10n.Browse.searchInspectorTip)
                    .type(.body3(.regular), style: .secondary)
            }
            .multilineTextAlignment(.center)
            .accessibilityElement(children: .combine)
            Spacer(minLength: .zero)
        }
        .padding(InspectorMetrics.padding)
    }
}

#Preview("Placeholder") {
    SearchInspectorPlaceholder {}
        .frame(width: 320, height: 600)
        .background(Color.regularCard)
        .regularPalette()
}

#Preview("Placeholder, dark") {
    SearchInspectorPlaceholder {}
        .frame(width: 320, height: 600)
        .background(Color.regularCard)
        .regularPalette()
        .preferredColorScheme(.dark)
}
