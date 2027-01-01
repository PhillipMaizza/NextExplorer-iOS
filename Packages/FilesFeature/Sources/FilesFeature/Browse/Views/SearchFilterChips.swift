import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Constants {
    static let rowSpacing: CGFloat = .space8
    static let chipHorizontalPadding: CGFloat = .space16
    static let chipVerticalPadding: CGFloat = .space8
    /// The header's side margin, which the row reaches past.
    static let edgeInset: CGFloat = .space16
}

struct SearchFilterChips: View {
    @Environment(\.isRegularLayout) private var isRegularLayout
    @Environment(\.colorScheme) private var colorScheme
    let availableCategories: [FileCategory]
    let selectedCategories: Set<FileCategory>
    let onToggle: (FileCategory) -> Void
    let onSelectAll: () -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Constants.rowSpacing) {
                    chip(
                        title: L10n.Filter.all,
                        isSelected: selectedCategories.isEmpty,
                        action: onSelectAll
                    )
                    ForEach(Array(availableCategories.enumerated()), id: \.element) { index, category in
                        chip(
                            title: category.title,
                            isSelected: selectedCategories.contains(category)
                        ) {
                            onToggle(category)
                        }
                        .transition(.scale(scale: DSMotion.swapScale).combined(with: .opacity))
                        .animation(DSMotion.pop.delay(Double(index) * DSMotion.staggerStep), value: availableCategories)
                    }
                }
            }
            // Runs to the screen edges, starting in line with the header's text.
            .contentMargins(.horizontal, Constants.edgeInset, for: .scrollContent)
            .scrollStartOnResize()
            .scrollClipDisabled()
            .onChange(of: selectedCategories) { previous, current in
                guard let added = current.subtracting(previous).first else { return }
                withAnimation(DSMotion.pop) { proxy.scrollTo(added) }
            }
            .padding(.horizontal, -Constants.edgeInset)
            .animation(
                DSMotion.pop,
                value: selectedCategories
            )
        }
    }

    private func chip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .type(.body3(isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? Color.primaryInverted : Color.secondaryDS)
                .padding(.horizontal, Constants.chipHorizontalPadding)
                .padding(.vertical, Constants.chipVerticalPadding)
                // A filled pill: the picked chip in the text colour, the rest on the surface.
                .background(
                    Capsule()
                        .fill(
                            isSelected
                                ? Color.primaryDS
                                : colorScheme.surfaceFill(isRegular: isRegularLayout)
                        )
                )
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .dsMinimumHitTarget()
        .hapticFeedback(.selection, trigger: isSelected)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier(AccessibilityIdentifiers.Browse.filterChip)
    }
}

extension FileCategory {
    static func counts(in results: [SearchResultItem]) -> [FileCategory: Int] {
        Dictionary(results.map { (BrowseFeature.State.category(of: $0), 1) }, uniquingKeysWith: +)
    }

    static func present(in results: [SearchResultItem]) -> [FileCategory] {
        let counts = counts(in: results)
        return allCases.filter { counts[$0] != nil }
    }

    var title: String {
        switch self {
        case .folder: L10n.Filter.folders
        case .image: L10n.Filter.images
        case .video: L10n.Filter.videos
        case .audio: L10n.Filter.audio
        case .document: L10n.Filter.documents
        case .archive: L10n.Filter.archives
        case .other: L10n.Filter.other
        }
    }

    var icon: Image {
        switch self {
        case .folder: IconKit.folder
        case .image: IconKit.photo
        case .video: IconKit.film
        case .audio: IconKit.music
        case .document: IconKit.document
        case .archive: IconKit.archiveDocument
        case .other: IconKit.moreOptions
        }
    }
}

#Preview("No filter") {
    SearchFilterChips(
        availableCategories: [.folder, .image, .video, .document, .other],
        selectedCategories: [],
        onToggle: { _ in },
        onSelectAll: {}
    )
    .padding()
}

#Preview("No filter, dark") {
    SearchFilterChips(
        availableCategories: [.folder, .image, .video, .document],
        selectedCategories: [],
        onToggle: { _ in },
        onSelectAll: {}
    )
    .padding()
    .background(Color.backgroundPrimary)
    .preferredColorScheme(.dark)
}

#Preview("Filtered") {
    SearchFilterChips(
        availableCategories: [.folder, .image, .video, .audio, .document, .archive, .other],
        selectedCategories: [.image, .video],
        onToggle: { _ in },
        onSelectAll: {}
    )
    .padding()
}
