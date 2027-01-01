import CoreModels
import SwiftUI

#if os(macOS)
    /// macOS has no inset grouped list style, and a grouped `Form` caps itself at a narrow
    /// readable width. So the Mac draws the grouped look itself: each `Section` becomes a full
    /// width rounded card with dividers between rows, laid out lazily so large folders stay
    /// cheap. List only modifiers at call sites (row backgrounds, insets, separators) are
    /// ignored here; actions that were swipe only need a context menu on the Mac.
    public struct DSGroupedList<Content: View>: View {
        private let content: Content

        public init(@ViewBuilder content: () -> Content) {
            self.content = content()
        }

        public init<Data: RandomAccessCollection, RowContent: View>(
            _ data: Data,
            @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
        ) where Data.Element: Identifiable, Content == ForEach<Data, Data.Element.ID, RowContent> {
            content = ForEach(data, content: rowContent)
        }

        @Environment(\.groupedListRowVerticalPadding) private var rowVerticalPadding
        @Environment(\.isGroupedListRowHoverEnabled) private var isRowHoverEnabled
        @Environment(\.isGroupedListNativeForm) private var isNativeForm

        public var body: some View {
            if isNativeForm {
                // A narrow window (Settings) reads best as the system's own grouped form.
                Form { content }
                    .formStyle(.grouped)
                    .buttonStyle(.plain)
                    .toggleStyle(.switch)
            } else {
                cardList
            }
        }

        private var cardList: some View {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: .space24) {
                    ForEach(sections: content) { section in
                        sectionCard(section)
                    }
                }
                .padding(.space16)
            }
            // Row defaults matching an iOS list: navigation rows and buttons read as rows rather
            // than bezeled push buttons, and toggles are switches rather than checkboxes. An
            // explicit style at a call site still wins.
            .buttonStyle(.plain)
            .toggleStyle(.switch)
        }

        private func sectionCard(_ section: SectionConfiguration) -> some View {
            VStack(alignment: .leading, spacing: .space8) {
                if !section.header.isEmpty {
                    section.header
                        .type(.body2(.semibold), style: .secondary)
                        .padding(.horizontal, .space16)
                }
                if !section.content.isEmpty {
                    LazyVStack(spacing: 0) {
                        ForEach(subviews: section.content) { row in
                            row
                                .padding(.horizontal, .space16)
                                .padding(.vertical, rowVerticalPadding ?? .space12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .modifier(RowHover(isEnabled: isRowHoverEnabled))
                            if row.id != section.content.last?.id {
                                Divider().padding(.leading, .space16)
                            }
                        }
                    }
                    .background(
                        Color.backgroundSecondary,
                        in: RoundedRectangle(cornerRadius: .radiusLarge, style: .continuous)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: .radiusLarge, style: .continuous))
                }
                if !section.footer.isEmpty {
                    section.footer
                        .type(.body3(.regular), style: .secondary)
                        .padding(.horizontal, .space16)
                }
            }
        }
    }

    /// Full row hover fill; the card's clip shape rounds it at the first and last row.
    private struct RowHover: ViewModifier {
        let isEnabled: Bool
        @State private var isHovering = false

        func body(content: Content) -> some View {
            if isEnabled {
                content
                    .background(Color.primaryDS.opacity(isHovering ? .opacityHover : 0))
                    .onHover { isHovering = $0 }
            } else {
                content
            }
        }
    }
#elseif os(iOS)
    public struct DSGroupedList<Content: View>: View {
        private let content: Content
        @Environment(\.isRegularLayout) private var isRegularLayout

        public init(@ViewBuilder content: () -> Content) {
            self.content = content()
        }

        public init<Data: RandomAccessCollection, RowContent: View>(
            _ data: Data,
            @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
        ) where Data.Element: Identifiable, Content == ForEach<Data, Data.Element.ID, RowContent> {
            content = ForEach(data, content: rowContent)
        }

        public var body: some View {
            List {
                if isRegularLayout {
                    content
                } else {
                    Group { content }
                        .listRowBackground(Color.backgroundSecondary)
                        .phoneRowInsets()
                }
            }
            .largeTextLabels()
        }
    }

    private extension View {
        @ViewBuilder
        func phoneRowInsets() -> some View {
            if #available(iOS 26.0, *) {
                listRowInsets(.horizontal, .space16)
            } else {
                self
            }
        }
    }
#endif

extension EnvironmentValues {
    @Entry var groupedListRowVerticalPadding: CGFloat?
    @Entry var isGroupedListRowHoverEnabled = false
    @Entry var isGroupedListNativeForm = false
}

public extension View {
    /// Overrides the vertical padding of every row in a `DSGroupedList` on macOS. iOS rows keep
    /// the system list metrics.
    func groupedListRowVerticalPadding(_ padding: CGFloat) -> some View {
        environment(\.groupedListRowVerticalPadding, padding)
    }

    /// On macOS, fills a whole row (edge to edge inside its card) while the pointer is over it,
    /// for lists whose rows are clickable items. iOS has no hover.
    func groupedListRowHover() -> some View {
        environment(\.isGroupedListRowHoverEnabled, true)
    }

    /// On macOS, renders every `DSGroupedList` below as a native grouped `Form`, for a window
    /// as narrow as the Settings window. iOS lists are unaffected.
    func groupedListUsesNativeForm() -> some View {
        environment(\.isGroupedListNativeForm, true)
    }
}

#Preview("Grouped list") {
    DSGroupedList {
        Section("Folders") {
            ForEach(["Files", SampleName.photos, "Music"], id: \.self) { name in
                Label { Text(name) } icon: { IconKit.folderFill }
            }
        }
        Section(SampleName.documents) {
            ForEach(["Report.pdf", "Notes.txt"], id: \.self) { name in
                Label { Text(name) } icon: { IconKit.document.iconFrame(.size16) }
            }
        }
    }
    .listStyle(.insetGrouped)
}
