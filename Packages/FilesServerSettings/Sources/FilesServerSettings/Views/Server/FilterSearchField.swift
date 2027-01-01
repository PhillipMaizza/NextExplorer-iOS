import DesignSystem
import FilesSupport
import Localization
import SwiftUI

struct FilterSearchField<Filters: View>: View {
    let prompt: String
    @Binding var query: String
    let isNarrowed: Bool
    let onSubmit: () -> Void
    @ViewBuilder let filters: () -> Filters
    @State private var isShowingFilters = false

    var body: some View {
        HStack(alignment: .bottom, spacing: .space8) {
            DSTextField(L10n.Common.search, text: $query, prompt: Text(prompt))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .onSubmit(onSubmit)
            Button { isShowingFilters = true } label: {
                IconKit.sliders
                    .iconFrame(.iconMedium)
                    .foregroundStyle(isNarrowed ? Color.onAccent : Color.primaryDS)
                    .frame(width: .size44, height: .size44)
                    .background(isNarrowed ? Color.accent : Color.buttonFill, in: Circle())
            }
            .buttonStyle(DSPressableButtonStyle())
            .accessibilityLabel(L10n.Common.filters)
            .accessibilityAddTraits(isNarrowed ? .isSelected : [])
        }
        .dsSheet(isPresented: $isShowingFilters) {
            DSDynamicHeightSheet(maxHeightFraction: DSSheetHeight.tallFraction) {
                VStack(alignment: .leading, spacing: ServerSettingsMetrics.contentSpacing) {
                    DSSheetHeader(
                        icon: IconKit.sliders,
                        title: L10n.Common.filters,
                        closeAccessibilityLabel: L10n.Common.close
                    ) { isShowingFilters = false }
                    filters()
                }
                .padding(.space24)
            }
        }
    }
}

#Preview("No filter") {
    FilterSearchField(prompt: "A name or a path", query: .constant(""), isNarrowed: false, onSubmit: {}) {
        Text("Filters")
    }
    .padding()
}

#Preview("Narrowed, dark") {
    FilterSearchField(prompt: "A name or a path", query: .constant("notes"), isNarrowed: true, onSubmit: {}) {
        Text("Filters")
    }
    .padding()
    .preferredColorScheme(.dark)
}
