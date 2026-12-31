import ComposableArchitecture
import DesignSystem
import Localization
import SwiftUI

private enum Metrics {
    static let width: CGFloat = 480
}

#if os(macOS)
    public extension View {
        func macTipJarSheet(_ store: Binding<StoreOf<TipJarFeature>?>, reportURL: URL) -> some View {
            sheet(item: store) { tipStore in
                TipJarDialog(store: tipStore, reportURL: reportURL) { store.wrappedValue = nil }
            }
        }
    }
#endif

struct TipJarDialog: View {
    let store: StoreOf<TipJarFeature>
    let reportURL: URL
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: .space16) {
            if store.purchase == .thanked {
                SupportThanks(onDone: onClose)
            } else {
                HStack(spacing: .space12) {
                    SupportHeart(size: .size40)
                    Text(L10n.TipJar.title).type(.headline4)
                        .accessibilityAddTraits(.isHeader)
                }
                SupportContent(store: store, reportURL: reportURL)
                DialogButtons(
                    confirmTitle: nil,
                    cancelTitle: L10n.Common.close,
                    onCancel: onClose,
                    onConfirm: {}
                )
            }
        }
        .dialogPadding()
        .frame(width: Metrics.width)
        .fittedSheetHeight()
        .regularSheetSurface()
        .presentationSizing(.fitted)
        .task { store.send(.task) }
    }
}

@MainActor
private func supportDialogPreview(_ store: StoreOf<TipJarFeature>) -> some View {
    TipJarDialog(store: store, reportURL: URL(fileURLWithPath: "/"), onClose: {})
}

#Preview("Loaded") { supportDialogPreview(PreviewTips.store()) }

#Preview("Loading") { supportDialogPreview(PreviewTips.store(phase: .loading)) }

#Preview("Giving") { supportDialogPreview(PreviewTips.store(purchase: .purchasing(TipProductID.medium))) }

#Preview("Failed") { supportDialogPreview(PreviewTips.store(purchase: .failed(L10n.TipJar.errorPurchase))) }

#Preview("Thank you") { supportDialogPreview(PreviewTips.store(purchase: .thanked)) }
