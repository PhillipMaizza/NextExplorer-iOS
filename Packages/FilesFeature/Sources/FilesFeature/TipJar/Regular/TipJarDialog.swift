import ComposableArchitecture
import DesignSystem
import Localization
import SwiftUI

private enum Metrics {
    static let spacing: CGFloat = .space16
    static let width: CGFloat = 520
}

#if os(macOS)
    public extension View {
        func macTipJarSheet(_ store: Binding<StoreOf<TipJarFeature>?>) -> some View {
            sheet(item: store) { tipStore in
                TipJarDialog(store: tipStore) { store.wrappedValue = nil }
            }
        }
    }
#endif

struct TipJarDialog: View {
    @Bindable var store: StoreOf<TipJarFeature>
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Metrics.spacing) {
            VStack(alignment: .leading, spacing: .space8) {
                Text(L10n.TipJar.title).type(.headline4)
                Text(L10n.TipJar.explanation)
                    .type(.body2(.regular), style: .secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let error = store.errorMessage {
                DSNote(error, kind: .error)
            }
            if let notice = store.noticeMessage {
                DSNote(notice, kind: .info)
            }
            tiers
            DialogButtons(
                confirmTitle: nil,
                cancelTitle: L10n.Common.close,
                onCancel: onClose,
                onConfirm: {}
            )
        }
        .padding(.space24)
        .frame(width: Metrics.width)
        .fittedSheetHeight()
        .macSheetSurface()
        .presentationSizing(.fitted)
        .task { store.send(.task) }
    }

    @ViewBuilder
    private var tiers: some View {
        switch store.productsPhase {
        case .idle, .loading:
            RegularSpinner()
                .frame(maxWidth: .infinity)
                .macMinHeight(points: ControlHeight.formRow.points(ofRows: TipProductID.all.count))
        case let .failed(message, _):
            TipLoadFailure(message: message) { store.send(.task) }
        case .loaded:
            FormGroup {
                ForEach(store.products) { tierRow($0) }
            }
        }
    }

    private func tierRow(_ product: TipProduct) -> some View {
        FormRow {
            HStack(spacing: .space12) {
                Text(product.emoji)
                    .type(.headline4)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: .space4) {
                    HStack(spacing: .space8) {
                        Text(product.displayName).type(.body2(.semibold))
                        if product.id == TipProductID.featured {
                            DSChip(text: L10n.TipJar.mostPopular, tone: .amber, size: .small)
                        }
                    }
                    Text(Self.note(for: product.id))
                        .type(.body3(.regular))
                        .foregroundStyle(Color.macChromeSecondary)
                }
            }
            .padding(.vertical, .space8)
        } control: {
            if store.purchasingID == product.id {
                RegularSpinner()
            } else {
                Button(product.displayPrice) { store.send(.tipTapped(product.id)) }
                    .buttonStyle(.macDS(.primary, size: .small))
                    .disabled(store.purchasingID != nil)
                    .accessibilityLabel(L10n.Common.pair(product.displayName, product.displayPrice))
            }
        }
    }
}

private struct TipLoadFailure: View {
    let message: String
    let onRetry: () -> Void
    @Environment(\.macInsetFill) private var fill

    var body: some View {
        HStack(spacing: .space12) {
            IconKit.errorFill
                .iconFrame(.iconSmall)
                .foregroundStyle(Color.negative)
                .accessibilityHidden(true)
            Text(message)
                .type(.body3(.regular))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(L10n.Common.retry, action: onRetry)
                .buttonStyle(.macDS(.outline, size: .small))
        }
        .padding(.space12)
        .background(
            RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
                .fill(fill)
        )
        .accessibilityElement(children: .contain)
    }
}

extension TipJarDialog {
    static func note(for id: String) -> String {
        switch id {
        case TipProductID.coffee: L10n.TipJar.noteCoffee
        case TipProductID.cake: L10n.TipJar.noteCake
        default: L10n.TipJar.noteGenerous
        }
    }
}

@MainActor
private func macTipJarPreview(_ mutate: (inout TipJarFeature.State) -> Void) -> some View {
    var state = TipJarFeature.State()
    mutate(&state)
    return TipJarDialog(store: Store(initialState: state) { EmptyReducer() }, onClose: {})
}

#Preview("Loaded") {
    macTipJarPreview {
        $0.productsPhase = .loaded
        $0.products = PreviewTips.products
    }
}

#Preview("Purchasing") {
    macTipJarPreview {
        $0.productsPhase = .loaded
        $0.products = PreviewTips.products
        $0.purchasingID = TipProductID.cake
    }
}

#Preview("Error") {
    macTipJarPreview {
        $0.productsPhase = .loaded
        $0.products = PreviewTips.products
        $0.errorMessage = "Purchase failed. Please try again."
    }
}

#Preview("Loading") { macTipJarPreview { $0.productsPhase = .loading } }

#Preview("Failed load") { macTipJarPreview { $0.productsPhase = .failed("Couldn't load tips.") } }
