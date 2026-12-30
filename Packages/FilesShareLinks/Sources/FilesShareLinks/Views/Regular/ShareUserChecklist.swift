#if os(iOS)
    import CoreModels
    import DesignSystem
    import FilesSupport
    import Localization
    import SwiftUI

    private enum Metrics {
        static let rowAvatar: CGFloat = .size24
        static let estimatedRowHeight: CGFloat = .size48
    }

    struct ShareUserChecklist: View {
        let users: [User]
        let selectedUserIDs: Set<User.ID>
        let visibleRows: CGFloat
        var shouldFocusSearch = false
        let onToggleUser: (User.ID) -> Void

        @State private var query = ""
        @State private var rowHeight: CGFloat?
        @FocusState private var isSearchFocused: Bool

        private var listHeight: CGFloat {
            (rowHeight ?? Metrics.estimatedRowHeight) * min(visibleRows, CGFloat(users.count))
        }

        var body: some View {
            let matches = users.matching(query)
            VStack(alignment: .leading, spacing: .space8) {
                ShareUserSearchField(query: $query, isFocused: $isSearchFocused)
                Group {
                    if matches.isEmpty {
                        Text(L10n.EmptyState.noSearchMatches(query))
                            .type(.body3(.regular), style: .secondary)
                            .padding(.space8)
                    } else {
                        ScrollView {
                            VStack(spacing: .zero) {
                                ForEach(matches) { row($0) }
                            }
                        }
                        .scrollBounceBehavior(.basedOnSize)
                    }
                }
                .frame(idealHeight: listHeight, maxHeight: listHeight, alignment: .top)
            }
            .onAppear { isSearchFocused = shouldFocusSearch }
        }

        private func row(_ user: User) -> some View {
            let isSelected = selectedUserIDs.contains(user.id)
            return Button { onToggleUser(user.id) } label: {
                HStack(spacing: .space12) {
                    SharePersonLabel(
                        name: user.displayLabel,
                        email: user.email,
                        avatarSize: Metrics.rowAvatar,
                        nameType: .body2(.regular),
                        nameLineLimit: 2
                    )
                    Spacer(minLength: .zero)
                    DSSelectionIndicator(isSelected: isSelected)
                }
                .padding(.horizontal, .space8)
                .padding(.vertical, .space8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { rowHeight = min(rowHeight ?? $0, $0) }
        }
    }

    private struct ChecklistPreview: View {
        @State var selected: Set<User.ID>

        var body: some View {
            ShareUserChecklist(
                users: Share.previewShareableUsers,
                selectedUserIDs: selected,
                visibleRows: ShareUserListMetrics.visibleRows,
                onToggleUser: { id in
                    if selected.contains(id) {
                        selected.remove(id)
                    } else {
                        selected.insert(id)
                    }
                }
            )
            .padding(InspectorMetrics.padding)
            .frame(width: InspectorMetrics.width)
        }
    }

    #Preview("Nobody picked") {
        ChecklistPreview(selected: [])
    }

    #Preview("One picked, dark") {
        ChecklistPreview(selected: [Share.previewShareableUsers[0].id])
            .preferredColorScheme(.dark)
    }
#endif
