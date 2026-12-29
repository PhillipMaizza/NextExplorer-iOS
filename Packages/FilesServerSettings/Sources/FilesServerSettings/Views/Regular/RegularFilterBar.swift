import DesignSystem
import FilesSupport
import Localization
import SwiftUI

private enum Metrics {
    static let searchMaxWidth: CGFloat = 320
    static let popoverWidth: CGFloat = .dialogWidthSmall
}

struct RegularFilterBar<Filters: View, Trailing: View>: View {
    let prompt: String
    @Binding var query: String
    let isNarrowed: Bool
    let onSubmit: () -> Void
    let onReset: () -> Void
    @ViewBuilder let filters: () -> Filters
    @ViewBuilder let trailing: () -> Trailing
    @State private var isShowingFilters = false

    var body: some View {
        HStack(spacing: .space8) {
            RegularSearchField(prompt, text: $query)
                .onSubmit(onSubmit)
                .frame(maxWidth: Metrics.searchMaxWidth)
            Button { isShowingFilters.toggle() } label: {
                Label { Text(L10n.Common.filters) } icon: {
                    IconKit.funnel.foregroundStyle(isNarrowed ? Color.accentText : Color.primaryDS)
                }
                .labelStyle(.titleAndIcon)
            }
            .buttonStyle(.ds(.secondary))
            .accessibilityAddTraits(isNarrowed ? .isSelected : [])
            .dsPopover(isPresented: $isShowingFilters) {
                VStack(alignment: .leading, spacing: .space16) {
                    filters()
                    Button(L10n.Common.resetFilters, action: onReset)
                        .buttonStyle(.ds(.secondary, width: .full))
                        .disabled(!isNarrowed)
                }
                .padding(.space16)
                .frame(width: Metrics.popoverWidth)
            }
            Spacer(minLength: .zero)
            trailing()
        }
    }
}

#Preview("Filter bar") {
    RegularFilterBar(
        prompt: L10n.ActivityLog.searchPlaceholder,
        query: .constant(""),
        isNarrowed: true,
        onSubmit: {},
        onReset: {},
        filters: { Text(L10n.ActivityLog.filterAction) },
        trailing: { Button(L10n.ActivityLog.refresh) {}.buttonStyle(.ds(.secondary, size: .small)) }
    )
    .padding(.space24)
    .previewCanvasWidth(.table)
    .background(Color.regularCard)
}
