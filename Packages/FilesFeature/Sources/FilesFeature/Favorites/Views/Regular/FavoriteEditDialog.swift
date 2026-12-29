import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSettings
import Localization
import SwiftUI

private enum Metrics {
    static let width: CGFloat = 520
    static let tile: CGFloat = .size56
    static let iconColumns = 9
    static let iconCell: CGFloat = .size44
    static let iconGlyph: CGFloat = .size20
    static let selectedOpacity: Double = .opacityWash
    static let selectedRing: CGFloat = 1.5
    static let swatch: CGFloat = .size32
    static let swatchRing: CGFloat = .borderWidthStrong
    static let swatchGap: CGFloat = .space4 + .space2
}

private enum SelectionID {
    case icon
}

struct FavoriteEditDialog: View {
    @Bindable var store: StoreOf<FavoriteEditFeature>
    let onClose: () -> Void

    @Namespace private var selection

    var body: some View {
        FormSheet(
            title: L10n.Favorites.editTitle,
            confirmTitle: L10n.Favorites.editSave,
            isConfirmEnabled: store.isSaveEnabled,
            phase: FormSheetPhase(isWorking: store.isSaving),
            errorMessage: store.errorMessage,
            width: Metrics.width,
            layout: .stacked,
            onCancel: onClose,
            onConfirm: { store.send(.saveButtonTapped) },
            content: {
                nameRow
                palette
            },
            below: { EmptyView() }
        )
    }

    private var nameRow: some View {
        VStack(alignment: .leading, spacing: .space4) {
            HStack(spacing: .space12) {
                FolderTile(
                    size: Metrics.tile,
                    glyph: FavoriteIcon.symbol(for: store.iconDraft),
                    tint: store.tint
                )
                .symbolVariant(store.iconVariant)
                .contentTransition(.symbolEffect(.replace))
                .accessibilityHidden(true)
                DSTextField(
                    L10n.Favorites.editNameLabel,
                    text: $store.nameDraft.sending(\.nameChanged),
                    prompt: store.favorite.folderName,
                    error: store.nameErrorText
                )
                .autocorrectionDisabled()
                .environment(\.hasOuterFieldLabel, true)
            }
        }
    }

    private var palette: some View {
        VStack(spacing: .space12) {
            HStack(spacing: .space12) {
                sectionTitle(L10n.Favorites.editIconLabel)
                DSSegmentedControl(
                    L10n.Favorites.editIconLabel,
                    options: FavoriteEditFeature.IconStyle.allCases,
                    selection: $store.iconStyleDraft.sending(\.iconStyleSelected),
                    label: \.title
                )
            }
            LazyVGrid(
                columns: Array(
                    repeating: GridItem(.flexible(), spacing: .space4),
                    count: Metrics.iconColumns
                ),
                spacing: .space4
            ) {
                ForEach(
                    FavoriteIcon.names(isSolid: store.iconStyleDraft == .solid, keeping: store.iconDraft),
                    id: \.self
                ) { name in
                    iconCell(name)
                }
            }
            Rectangle()
                .fill(Color.regularLine)
                .frame(height: .borderWidthHairline)
            HStack(spacing: .space12) {
                sectionTitle(L10n.Favorites.editColorLabel)
                swatches
            }
        }
        .padding(.space16)
        .background(RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous).fill(Color.regularField))
        .overlay(RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous).strokeBorder(Color.regularLine))
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .type(.body2(.semibold), style: .secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func iconCell(_ name: String) -> some View {
        let isSelected = store.iconDraft == name
        let shape = RoundedRectangle(cornerRadius: .radiusSmall, style: .continuous)
        return Button { store.send(.iconSelected(name), animation: DSMotion.listDiff) } label: {
            FavoriteIcon.symbol(for: name)
                .resizable()
                .scaledToFit()
                .symbolVariant(store.iconVariant)
                .foregroundStyle(isSelected ? store.tint : Color.secondaryDS)
                .frame(width: Metrics.iconGlyph, height: Metrics.iconGlyph)
                .frame(maxWidth: .infinity)
                .frame(height: Metrics.iconCell)
                .background {
                    if isSelected {
                        shape
                            .fill(store.tint.opacity(Metrics.selectedOpacity))
                            .overlay(shape.strokeBorder(store.tint, lineWidth: Metrics.selectedRing))
                            .matchedGeometryEffect(id: SelectionID.icon, in: selection)
                    }
                }
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var swatches: some View {
        HStack(spacing: .space8) {
            swatch(Color.accent, isSelected: store.colorDraft == nil) {
                store.send(.colorSelected(nil), animation: DSMotion.listDiff)
            }
            .accessibilityLabel(L10n.Favorites.editColorDefault)
            ForEach(FavoriteColor.palette) { option in
                swatch(option.color, isSelected: FavoriteColor.matches(store.colorDraft, option.hex)) {
                    store.send(.colorSelected(option.hex), animation: DSMotion.listDiff)
                }
                .accessibilityLabel(option.name)
            }
        }
    }

    private func swatch(_ color: Color, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                if isSelected {
                    Circle().strokeBorder(color, lineWidth: Metrics.swatchRing)
                    Circle().fill(color).padding(Metrics.swatchGap)
                } else {
                    Circle().fill(color)
                }
            }
            .frame(width: Metrics.swatch, height: Metrics.swatch)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview("Outline, blue") { favoriteEditPreview() }

#Preview("Solid, default colour") { favoriteEditPreview(icon: "solid:StarIcon", color: nil) }

#Preview("Empty name") { favoriteEditPreview { $0.nameDraft = "" } }
