import DesignSystem
import Localization
import SwiftUI

public protocol SortChoice: Hashable {
    var title: String { get }
}

extension SortOption: SortChoice {}

public struct SortMenu<Option: SortChoice>: View {
    private let options: [Option]
    private let sortOption: Option
    private let sortDirection: SortDirection
    private let onSelectOption: (Option) -> Void
    private let onSelectDirection: (SortDirection) -> Void
    private let isDisabled: Bool

    @State private var selectedOption: Option?
    @State private var selectedDirection: SortDirection?

    public init(
        options: [Option],
        sortOption: Option,
        sortDirection: SortDirection,
        onSelectOption: @escaping (Option) -> Void,
        onSelectDirection: @escaping (SortDirection) -> Void,
        isDisabled: Bool = false
    ) {
        self.options = options
        self.sortOption = sortOption
        self.sortDirection = sortDirection
        self.onSelectOption = onSelectOption
        self.onSelectDirection = onSelectDirection
        self.isDisabled = isDisabled
    }

    public var body: some View {
        Menu {
            Picker(L10n.Sort.sheetTitle, selection: $selectedOption) {
                ForEach(options, id: \.self) { option in
                    Text(option.title).tag(Optional(option))
                }
            }
            .pickerStyle(.inline)
            Picker(L10n.Sort.sheetTitle, selection: $selectedDirection) {
                ForEach(SortDirection.allCases, id: \.self) { direction in
                    Text(direction.title).tag(Optional(direction))
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            Label { Text(L10n.Common.sort) } icon: { IconKit.sort.foregroundStyle(Color.primaryDS) }
        }
        .tint(Color.primaryDS)
        .disabled(isDisabled)
        .accessibilityLabel(L10n.Common.sort)
        .help(L10n.Common.sort)
        .onChange(of: sortOption, initial: true) { selectedOption = sortOption }
        .onChange(of: sortDirection, initial: true) { selectedDirection = sortDirection }
        .onChange(of: selectedOption) { _, option in
            if let option, option != sortOption {
                onSelectOption(option)
            }
        }
        .onChange(of: selectedDirection) { _, direction in
            if let direction, direction != sortDirection {
                onSelectDirection(direction)
            }
        }
    }
}

#Preview {
    NavigationStack {
        Color.clear.toolbar {
            SortMenu(
                options: SortOption.allCases,
                sortOption: .name,
                sortDirection: .ascending,
                onSelectOption: { _ in },
                onSelectDirection: { _ in }
            )
        }
    }
}
