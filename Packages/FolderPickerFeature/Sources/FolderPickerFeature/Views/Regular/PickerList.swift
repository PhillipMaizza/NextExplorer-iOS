import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct PickerList<Row: Identifiable, RowLabel: View, Footer: View>: View {
    let rows: [Row]
    var isLastRowDivided = false
    let selection: Row.ID?
    let isFocused: FocusState<Bool>.Binding
    let onSelect: (Row.ID?) -> Void
    let onOpen: (Row) -> Void
    @ViewBuilder let label: (Row) -> RowLabel
    @ViewBuilder var footer: () -> Footer

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: .zero) {
                    ForEach(rows) { row in
                        rowView(row)
                    }
                    footer()
                }
                .padding(.horizontal, .space16)
            }
            .focusable()
            .focused(isFocused)
            .focusEffectDisabled()
            .onKeyPress(.downArrow) { move(by: 1) }
            .onKeyPress(.upArrow) { move(by: -1) }
            .onChange(of: selection) { _, id in
                if let id {
                    proxy.scrollTo(id)
                }
            }
        }
    }

    private func rowView(_ row: Row) -> some View {
        let isSelected = row.id == selection
        return label(row)
            .regularListRow(isSelected: isSelected)
            .modifier(PadRowSeparator(isVisible: isLastRowDivided || row.id != rows.last?.id))
            .id(row.id)
            .onTapGesture(count: 2) { onOpen(row) }
            .simultaneousGesture(TapGesture().onEnded {
                onSelect(row.id)
                isFocused.wrappedValue = true
            })
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { onSelect(row.id) }
            .accessibilityAction(named: L10n.Browse.open) { onOpen(row) }
    }

    private func move(by offset: Int) -> KeyPress.Result {
        let ids = rows.map(\.id)
        let current = selection.flatMap { ids.firstIndex(of: $0) }
        let index = current.map { $0 + offset } ?? (offset > 0 ? 0 : ids.count - 1)
        guard ids.indices.contains(index) else { return .handled }
        onSelect(ids[index])
        return .handled
    }
}

extension PickerList where Footer == EmptyView {
    init(
        rows: [Row],
        selection: Row.ID?,
        isFocused: FocusState<Bool>.Binding,
        onSelect: @escaping (Row.ID?) -> Void,
        onOpen: @escaping (Row) -> Void,
        @ViewBuilder label: @escaping (Row) -> RowLabel
    ) {
        self.init(
            rows: rows,
            selection: selection,
            isFocused: isFocused,
            onSelect: onSelect,
            onOpen: onOpen,
            label: label
        ) { EmptyView() }
    }
}

struct PadRowSeparator: ViewModifier {
    let isVisible: Bool

    func body(content: Content) -> some View {
        #if os(iOS)
            content
                .padding(.vertical, .space8)
                .overlay(alignment: .bottom) {
                    if isVisible {
                        Rectangle()
                            .fill(Color.regularLine)
                            .frame(height: .borderWidthHairline)
                            .padding(.leading, .space12 + PickerMetrics.tileSize + .space8)
                            .padding(.trailing, .space16)
                    }
                }
        #else
            content
        #endif
    }
}

private struct PreviewRow: Identifiable {
    let id: String
}

#Preview("Picker list") {
    @Previewable @State var selection: String? = SampleName.photos
    @Previewable @FocusState var isFocused: Bool
    PickerList(
        rows: [SampleName.documents, SampleName.photos, SampleName.projects].map(PreviewRow.init),
        selection: selection,
        isFocused: $isFocused,
        onSelect: { selection = $0 },
        onOpen: { _ in }
    ) { row in
        Text(row.id).frame(maxWidth: .infinity, alignment: .leading)
    }
    .frame(width: 320, height: 160)
    .regularListBox()
    .padding()
}
