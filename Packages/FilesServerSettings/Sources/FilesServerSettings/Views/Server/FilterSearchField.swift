import DesignSystem
import FilesSupport
import Localization
import SwiftUI

struct FilterSearchField<Filters: View>: View {
    let prompt: String
    var filtersTitle = L10n.Common.filters
    @Binding var query: String
    let isNarrowed: Bool
    let onSubmit: () -> Void
    let onReset: () -> Void
    @ViewBuilder let filters: () -> Filters
    @State private var isShowingFilters = false
    @FocusState private var isFocused: Bool

    var body: some View {
        SearchPill(text: $query, prompt: prompt, isFocused: $isFocused) {
            Button { isShowingFilters = true } label: {
                IconKit.funnel
                    .iconFrame(.size20)
                    .foregroundStyle(isNarrowed ? Color.onAccent : Color.primaryDS)
                    .frame(width: .size32, height: .size32)
                    .background(isNarrowed ? Color.accent : .clear, in: Circle())
                    .dsMinimumHitTarget()
            }
            .buttonStyle(DSPressableButtonStyle())
            .accessibilityLabel(L10n.Common.filters)
            .accessibilityAddTraits(isNarrowed ? .isSelected : [])
        }
        .onSubmit(onSubmit)
        .dsSheet(isPresented: $isShowingFilters) {
            DSDynamicHeightSheet(maxHeightFraction: DSSheetHeight.tallFraction) {
                VStack(alignment: .leading, spacing: ServerSettingsMetrics.contentSpacing) {
                    DSSheetHeader(
                        icon: IconKit.funnel,
                        title: filtersTitle,
                        closeAccessibilityLabel: L10n.Common.close
                    ) { isShowingFilters = false }
                    filters()
                }
                .padding(.space24)
            } footer: {
                DSSheetFooter {
                    Button(L10n.Common.resetFilters, action: onReset)
                        .buttonStyle(.ds(.secondary, width: .full))
                        .disabled(!isNarrowed)
                }
            }
        }
    }
}

#Preview("No filter") {
    FilterSearchField(
        prompt: "A name or a path",
        query: .constant(""),
        isNarrowed: false,
        onSubmit: {},
        onReset: {}
    ) {
        Text("Filters")
    }
    .padding()
}

#Preview("Narrowed, dark") {
    FilterSearchField(
        prompt: "A name or a path",
        query: .constant("notes"),
        isNarrowed: true,
        onSubmit: {},
        onReset: {}
    ) {
        Text("Filters")
    }
    .padding()
    .preferredColorScheme(.dark)
}
