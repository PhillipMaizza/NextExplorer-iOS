import AppStorageKeys
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

struct DefaultSortPickerView: View {
    @AppStorage(AppStorageKeys.defaultSortOption) private var option = SortOption.name
    @AppStorage(AppStorageKeys.defaultSortDirection) private var direction = SortDirection.ascending

    var body: some View {
        DSGroupedList {
            Section {
                ForEach(SortOption.allCases, id: \.self) { candidate in
                    DSRadioRow(
                        title: candidate.title,
                        icon: candidate.icon,
                        verticalPadding: .space4,
                        isSelected: candidate == option
                    ) {
                        option = candidate
                    }
                }
            } header: {
                SettingsSectionHeader(L10n.Sort.sheetTitle)
            }
            .listRowBackground(Color.backgroundSecondary)

            Section {
                ForEach(SortDirection.allCases, id: \.self) { candidate in
                    DSRadioRow(
                        title: candidate.title,
                        icon: candidate.icon,
                        verticalPadding: .space4,
                        isSelected: candidate == direction
                    ) {
                        direction = candidate
                    }
                }
            } header: {
                SettingsSectionHeader(L10n.Settings.rowSortOrder)
            } footer: {
                Text(L10n.Settings.defaultSortFooter)
                    .type(.body3(.regular), style: .tertiary)
                    .listFooterEdge()
            }
            .listRowBackground(Color.backgroundSecondary)
        }
        .scrollContentBackground(.hidden)
        .backgroundGradient()
        .navigationTitle(L10n.Settings.rowDefaultSort)
        .navigationBarTitleDisplayMode(.inline)
        .hapticFeedback(.selection, trigger: option)
        .hapticFeedback(.selection, trigger: direction)
    }
}

#Preview {
    NavigationStack {
        DefaultSortPickerView()
    }
}
