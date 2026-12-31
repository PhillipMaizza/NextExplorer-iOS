import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Constants {
    static let rowSpacing: CGFloat = .space8
    static let chipHorizontalPadding: CGFloat = .space16
    static let chipVerticalPadding: CGFloat = .space8
    static let countSpacing: CGFloat = .space8
    static let countTrailingPadding: CGFloat = .space12
    static let highestCount = 999
    /// The header's side margin, which the row reaches past.
    static let edgeInset: CGFloat = .space16
}

struct SearchFilterChips: View {
    @Environment(\.isRegularLayout) private var isRegularLayout
    @Environment(\.colorScheme) private var colorScheme
    let availableCategories: [FileCategory]
    var counts: [FileCategory: Int] = [:]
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
                            count: counts[category],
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

    private func shown(_ count: Int) -> String {
        count > Constants.highestCount ? "\(Constants.highestCount)+" : count.formatted()
    }

    private func chip(
        title: String,
        count: Int? = nil,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: Constants.countSpacing) {
                Text(title)
                    .type(.body3(isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? Color.primaryInverted : Color.secondaryDS)
                if let count {
                    Text(shown(count))
                        .type(.caption(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(
                            isSelected ? Color.primaryInverted.opacity(.opacityMuted) : Color.tertiaryText
                        )
                }
            }
            .padding(.leading, Constants.chipHorizontalPadding)
            .padding(.trailing, count == nil ? Constants.chipHorizontalPadding : Constants.countTrailingPadding)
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
        .accessibilityRepresentation { Button(title, action: action) }
        .accessibilityValue(count.map(L10n.Shared.itemCount) ?? "")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier(AccessibilityIdentifiers.Browse.filterChip)
    }
}

extension FileCategory {
    static func present(in results: [SearchResultItem]) -> [FileCategory] {
        let present = Set(results.map { BrowseFeature.State.category(of: $0) })
        return allCases.filter(present.contains)
    }

    static func counts(_ categories: [FileCategory]) -> [FileCategory: Int] {
        Dictionary(categories.map { ($0, 1) }, uniquingKeysWith: +)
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
        counts: [.folder: 2, .image: 148, .video: 9, .audio: 31, .document: 1250, .archive: 1, .other: 4],
        selectedCategories: [.image, .video],
        onToggle: { _ in },
        onSelectAll: {}
    )
    .padding()
}
