import CoreModels
import DesignSystem
import FilesSupport
import Localization
import NXTFoundation
import SwiftUI

private enum Constants {
    static let circleSize: CGFloat = 50
    static let ringWidth: CGFloat = 2
    static let ringGap: CGFloat = 3
    static let iconSize: CGFloat = .size18
    static let itemWidth: CGFloat = .size72
    static let badgeHeight: CGFloat = .size18
    static let badgeBorder: CGFloat = 2
    static let badgeOffset = CGSize(width: 3, height: 2)
    static let allFillOpacity: Double = 0.2
    static let compactCircleSize: CGFloat = .size40
    static let compactIconSize: CGFloat = .size16
    static let compactItemWidth: CGFloat = .size64
    static let compactLeading = PaneInset.sectionHeader - (compactItemWidth - compactCircleSize) / 2
    static let dimmedOpacity: Double = .opacityDim
    static let skeletonNameLengths = [7, 9, 6, 8, 7]
}

struct SharedPeopleRailSkeleton: View {
    private static let people = Constants.skeletonNameLengths.enumerated().map { index, length in
        SharedFeature.FilterOption(
            filter: .people([String(index)]),
            name: SkeletonEntry.text(length),
            count: 0
        )
    }

    var isCompact = false

    var body: some View {
        SharedPeopleRail(options: Self.people, selection: .all, onSelect: { _ in }, isCompact: isCompact)
            .redacted(reason: .placeholder)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// The filter row above the Shared list: All, Anyone, then each person with the number of
/// items they appear on. Tapping one narrows the list to it; tapping it again clears it. On By
/// me, people who share an item join the pick (`SharedFeature.State.filter(afterTapping:in:)`).
struct SharedPeopleRail: View {
    let options: [SharedFeature.FilterOption]
    let selection: SharedFeature.Filter
    let onSelect: (SharedFeature.Filter) -> Void
    /// Smaller circles for the Mac strip above the table.
    var isCompact = false

    var body: some View {
        if isCompact {
            rail.trailingFade()
        } else {
            rail.scrollClipDisabled()
        }
    }

    private var rail: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: .space12) {
                ForEach(options) { option in
                    SharedRailButton(
                        option: option,
                        isSelected: isSelected(option.filter),
                        isCompact: isCompact,
                        onTap: { onSelect(option.filter) }
                    )
                }
            }
            .padding(.leading, isCompact ? Constants.compactLeading : .space16)
            .padding(.trailing, .space16)
        }
        .scrollStartOnResize()
    }

    static let compactItemWidth = Constants.compactItemWidth

    nonisolated static func labelLines(for label: String) -> Int {
        label.contains(" ") ? 2 : 1
    }

    private func isSelected(_ filter: SharedFeature.Filter) -> Bool {
        guard let id = filter.personID, case let .people(picked) = selection else {
            return filter == selection
        }
        return picked.contains(id)
    }
}

private struct SharedRailButton: View {
    let option: SharedFeature.FilterOption
    let isSelected: Bool
    let isCompact: Bool
    let onTap: () -> Void
    @Environment(\.isRegularLayout) private var isRegularLayout
    @Environment(\.redactionReasons) private var redactionReasons

    private var innerSize: CGFloat {
        (isCompact ? Constants.compactCircleSize : Constants.circleSize) - 2 * (Constants.ringWidth + Constants.ringGap)
    }

    private var label: String {
        guard isCompact, option.filter.personID != nil else { return option.title }
        return option.title.firstWord
    }

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: .space4) {
                circle
                    .frame(width: innerSize, height: innerSize)
                    .padding(Constants.ringGap)
                    .overlay {
                        Circle().strokeBorder(
                            isSelected ? Color.accent : Color.clear,
                            lineWidth: Constants.ringWidth
                        )
                    }
                    .padding(Constants.ringWidth)
                    .overlay(alignment: .bottomTrailing) {
                        if !redactionReasons.contains(.placeholder) {
                            countBadge
                        }
                    }
                Text(label)
                    .type(.caption(isSelected ? .bold : .regular), style: isSelected ? .primaryOnSurface : .secondary)
                    .lineLimit(SharedPeopleRail.labelLines(for: label))
                    .minimumScaleFactor(RegularTableMetrics.textMinimumScale)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .help(option.name)
            }
            .frame(width: isCompact ? Constants.compactItemWidth : Constants.itemWidth)
            .contentShape(Rectangle())
            .opacity(option.isDimmed ? Constants.dimmedOpacity : 1)
        }
        .buttonStyle(DSPressableButtonStyle())
        .accessibilityLabel(option.filter.personID == nil ? label : option.name)
        .accessibilityValue(L10n.Shared.itemCount(option.count))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(AccessibilityIdentifiers.Shared.filter(option.filter.identifierSuffix))
    }

    @ViewBuilder
    private var circle: some View {
        switch option.filter {
        case .all:
            Circle()
                .fill(Color.accent.opacity(Constants.allFillOpacity))
                .overlay { glyph(IconKit.squareGrid, tint: isRegularLayout ? Color.accentText : .accent) }
        case .anyone:
            glyph(IconKit.web, tint: Color.secondaryDS)
                .frame(width: innerSize, height: innerSize)
                .background(Circle().fill(isCompact ? Color.clear : Color.backgroundSecondary))
                .overlay {
                    Circle().strokeBorder(Color.borderPrimary, lineWidth: .borderWidthHairline)
                }
        case .people:
            AvatarView.person(option.name, size: innerSize)
        }
    }

    private func glyph(_ image: Image, tint: Color) -> some View {
        image
            .resizable().scaledToFit()
            .fontWeight(.semibold)
            .foregroundStyle(tint)
            .frame(
                width: isCompact ? Constants.compactIconSize : Constants.iconSize,
                height: isCompact ? Constants.compactIconSize : Constants.iconSize
            )
    }

    private var countBadge: some View {
        Text(verbatim: "\(option.count)")
            .type(.badge)
            .foregroundStyle(Color.primaryInverted)
            .padding(.horizontal, .space4)
            .frame(minWidth: Constants.badgeHeight, minHeight: Constants.badgeHeight)
            .background(Capsule().fill(Color.primaryDS))
            .overlay(Capsule().strokeBorder(Color.backgroundPrimary, lineWidth: Constants.badgeBorder))
            .offset(Constants.badgeOffset)
            .accessibilityHidden(true)
    }
}

extension SharedFeature.Filter {
    var personID: String? {
        if case let .people(ids) = self, ids.count == 1 {
            return ids.first
        }
        return nil
    }

    var identifierSuffix: String {
        switch self {
        case .all: "all"
        case .anyone: "anyone"
        case let .people(ids): "person.\(ids.sorted().joined(separator: "."))"
        }
    }
}

private let previewOptions: [SharedFeature.FilterOption] = [
    .init(filter: .all, name: "", count: 6),
    .init(filter: .anyone, name: "", count: 4),
    .init(filter: .people(["u1"]), name: "Anna Moreau", count: 2),
    .init(filter: .people(["u2"]), name: "Jonas Keller", count: 2),
    .init(filter: .people(["u3"]), name: "Lea Sato", count: 1, isDimmed: true),
    .init(filter: .people(["u4"]), name: "Maria José García López", count: 1),
]

#Preview("Rail: All") {
    SharedPeopleRail(options: previewOptions, selection: .all, onSelect: { _ in })
        .padding(.vertical)
        .background(Color.backgroundPrimary)
}

#Preview("Rail: Anyone, dark") {
    SharedPeopleRail(options: previewOptions, selection: .anyone, onSelect: { _ in })
        .padding(.vertical)
        .background(Color.backgroundPrimary)
        .preferredColorScheme(.dark)
}

#Preview("Rail: two people") {
    SharedPeopleRail(options: previewOptions, selection: .people(["u1", "u2"]), onSelect: { _ in })
        .padding(.vertical)
        .background(Color.backgroundPrimary)
}

#Preview("Rail: compact, dark") {
    SharedPeopleRail(options: previewOptions, selection: .people(["u1"]), onSelect: { _ in }, isCompact: true)
        .padding(.vertical)
        .background(Color.backgroundPrimary)
        .preferredColorScheme(.dark)
}
