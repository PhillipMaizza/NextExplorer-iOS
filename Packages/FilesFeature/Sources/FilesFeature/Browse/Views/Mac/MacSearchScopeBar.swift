#if os(macOS)
    import AppKit
    import CoreModels
    import DesignSystem
    import SwiftUI

    struct MacSearchScopeBar: View {
        let availableCategories: [FileCategory]
        let counts: [FileCategory: Int]
        let selectedCategories: Set<FileCategory>
        let onToggle: (FileCategory) -> Void
        let onShowAll: () -> Void

        var body: some View {
            if !availableCategories.isEmpty {
                SearchFilterChips(
                    availableCategories: availableCategories,
                    counts: counts,
                    selectedCategories: selectedCategories,
                    onToggle: pick,
                    onSelectAll: onShowAll
                )
                .padding(.horizontal, PaneInset.sectionHeader)
                .padding(.bottom, .space12)
            }
        }

        private func pick(_ category: FileCategory) {
            if NSEvent.modifierFlags.contains(.command) {
                onToggle(category)
            } else if selectedCategories == [category] {
                onShowAll()
            } else {
                onShowAll()
                onToggle(category)
            }
        }
    }

    #Preview("Kinds") {
        MacSearchScopeBar(
            availableCategories: [.folder, .image, .document],
            counts: [.folder: 1, .image: 2, .document: 3],
            selectedCategories: [.image],
            onToggle: { _ in },
            onShowAll: {}
        )
        .previewCanvasWidth(.sheet)
    }

    #Preview("All") {
        MacSearchScopeBar(
            availableCategories: [.folder, .image, .document, .archive],
            counts: [.folder: 1, .image: 2, .document: 2, .archive: 1],
            selectedCategories: [],
            onToggle: { _ in },
            onShowAll: {}
        )
        .previewCanvasWidth(.sheet)
        .preferredColorScheme(.dark)
    }
#endif
