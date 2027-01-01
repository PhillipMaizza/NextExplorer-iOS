import ComposableArchitecture
import DesignSystem
import Localization
import SwiftUI

private enum Constants {
    static let maxHeightFraction: CGFloat = 0.9
}

struct TipJarSheet: View {
    let store: StoreOf<TipJarFeature>
    let reportURL: URL
    let onClose: () -> Void

    var body: some View {
        DSDynamicHeightSheet(maxHeightFraction: Constants.maxHeightFraction) {
            VStack(alignment: .leading, spacing: .space24) {
                if store.purchase == .thanked {
                    SupportThanks(onDone: onClose)
                } else {
                    DSSheetHeader(
                        icon: IconKit.heartFill,
                        title: L10n.TipJar.title,
                        closeAccessibilityLabel: L10n.Common.close,
                        onClose: onClose
                    )
                    SupportContent(store: store, reportURL: reportURL)
                }
            }
            .padding(.space24)
        } footer: {
            EmptyView()
        }
        .background(Color.backgroundPrimary.ignoresSafeArea())
        .task { store.send(.task) }
    }
}

@MainActor
private func supportSheetPreview(_ store: StoreOf<TipJarFeature>) -> some View {
    Color.clear.sheet(isPresented: .constant(true)) {
        TipJarSheet(store: store, reportURL: URL(fileURLWithPath: "/"), onClose: {})
    }
}

#Preview("Loaded") { supportSheetPreview(PreviewTips.store()) }

#Preview("Loading") { supportSheetPreview(PreviewTips.store(phase: .loading)) }

#Preview("Giving") { supportSheetPreview(PreviewTips.store(purchase: .purchasing(TipProductID.medium))) }

#Preview("Failed") { supportSheetPreview(PreviewTips.store(purchase: .failed(L10n.TipJar.errorPurchase))) }

#Preview("Thank you") { supportSheetPreview(PreviewTips.store(purchase: .thanked)) }
