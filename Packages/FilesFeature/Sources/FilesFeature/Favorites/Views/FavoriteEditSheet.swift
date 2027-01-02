import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSettings
import Localization
import SampleData
import SwiftUI

private enum Metrics {
    static let contentSpacing: CGFloat = .space24
    static let horizontalPadding: CGFloat = .space24
    static let verticalPadding: CGFloat = .space24
    static let iconCell: CGFloat = .size56
    static let iconGlyph: CGFloat = .size24
    static let iconColumnMin: CGFloat = .size56
    static let swatch: CGFloat = .size32
    static let selectionLineWidth: CGFloat = .borderWidthStrong
    static let selectionGap: CGFloat = .space4 + .space2
    static let swatchIdleBorderWidth: CGFloat = 1
    static let maxHeightFraction: CGFloat = 0.85
}

/// Edit a favorite's name, icon and colour: the iOS counterpart of the web
/// `FavoriteEditDialog.vue`. The favorite's path is fixed and shown read only.
struct FavoriteEditSheet: View {
    @Bindable var store: StoreOf<FavoriteEditFeature>
    let onClose: () -> Void
    @Environment(\.isRegularLayout) private var isRegularLayout

    private let iconColumns = [GridItem(.adaptive(minimum: Metrics.iconColumnMin), spacing: .space8)]

    var body: some View {
        if isRegularLayout {
            FavoriteEditDialog(store: store, onClose: onClose)
        } else {
            phoneBody
        }
    }

    private var phoneBody: some View {
        DSDynamicHeightSheet(maxHeightFraction: Metrics.maxHeightFraction) {
            VStack(alignment: .leading, spacing: Metrics.contentSpacing) {
                switch store.page {
                case .form: formPage
                case .iconPicker: iconPickerPage
                }
            }
            .padding(.horizontal, Metrics.horizontalPadding)
            .padding(.vertical, Metrics.verticalPadding)
            .animation(DSMotion.quickFade, value: store.page)
        }
        .dsDiscardGuard(isDirty: store.isDirty, canSave: store.isSaveEnabled) {
            store.send(.saveButtonTapped)
        }
    }

    private var iconTile: some View {
        FavoriteIcon.symbol(for: store.iconDraft)
            .resizable()
            .scaledToFit()
            .foregroundStyle(store.tint)
            .frame(width: .size20, height: .size20)
            .frame(width: EmptyGuideTile.cardSize, height: EmptyGuideTile.cardSize)
            .background(
                store.tint.opacity(.opacityWash),
                in: RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
            )
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var formPage: some View {
        DSSheetHeader(
            icon: FavoriteIcon.symbol(for: store.iconDraft),
            title: L10n.Favorites.editTitle,
            closeAccessibilityLabel: L10n.Common.close,
            leading: AnyView(iconTile),
            onClose: onClose
        )
        .environment(\.symbolVariants, store.iconVariant)

        DSFieldSection(L10n.Favorites.editNameLabel) {
            DSTextField(
                store.favorite.folderName,
                text: $store.nameDraft.sending(\.nameChanged),
                error: store.nameErrorText
            )
            .textInputAutocapitalization(.words)
            .autocorrectionDisabled()
            .submitLabel(.done)
        }

        DSFieldSection(L10n.Favorites.editColorLabel) { colorRow }

        DSFieldSection(L10n.Favorites.editIconLabel) {
            DSNavigationRow(
                title: L10n.ServerDetails.changeLogo,
                icon: FavoriteIcon.symbol(for: store.iconDraft)
            ) {
                store.send(.iconPickerOpened)
            }
            .environment(\.symbolVariants, store.iconVariant)
            .dsCard()
        }

        if let error = store.errorMessage {
            DSNote(error, kind: .error)
        }

        Button(L10n.Favorites.editSave) {
            store.send(.saveButtonTapped)
        }
        .buttonStyle(.ds(.primary, width: .full, isLoading: store.isSaving))
        .disabled(!store.isSaveEnabled)
    }

    @ViewBuilder
    private var iconPickerPage: some View {
        DSSheetHeader(
            icon: FavoriteIcon.symbol(for: store.iconDraft),
            title: L10n.Favorites.editIconLabel,
            closeAccessibilityLabel: L10n.Common.close,
            back: .init(accessibilityLabel: L10n.Common.back) { store.send(.iconPickerClosed) },
            onClose: onClose
        )

        DSSegmentedControl(
            options: FavoriteEditFeature.IconStyle.allCases,
            selection: $store.iconStyleDraft.sending(\.iconStyleSelected),
            label: \.title
        )
        iconGrid
    }

    private var colorRow: some View {
        HStack(spacing: .space12) {
            swatchButton(fill: defaultSwatchFill, isSelected: store.colorDraft == nil) {
                store.send(.colorSelected(nil))
            }
            .accessibilityLabel(L10n.Favorites.editColorDefault)

            ForEach(FavoriteColor.palette) { swatch in
                swatchButton(
                    fill: AnyShapeStyle(swatch.color),
                    isSelected: FavoriteColor.matches(store.colorDraft, swatch.hex)
                ) {
                    store.send(.colorSelected(swatch.hex))
                }
                .accessibilityLabel(swatch.name)
            }
        }
    }

    private var defaultSwatchFill: AnyShapeStyle {
        AnyShapeStyle(FavoriteColor.resolve(nil) ?? Color.accent)
    }

    private func swatchButton(
        fill: AnyShapeStyle,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            ZStack {
                if isSelected {
                    Circle().strokeBorder(fill, lineWidth: Metrics.selectionLineWidth)
                    Circle().fill(fill).padding(Metrics.selectionGap)
                } else {
                    Circle()
                        .fill(fill)
                        .overlay(
                            Circle().strokeBorder(
                                Color.borderPrimary.opacity(.opacityDim),
                                lineWidth: Metrics.swatchIdleBorderWidth
                            )
                        )
                }
            }
            .frame(width: Metrics.swatch, height: Metrics.swatch)
            .dsMinimumHitTarget()
        }
        .buttonStyle(DSPressableButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var iconNames: [String] {
        FavoriteIcon.names(isSolid: store.iconStyleDraft == .solid, keeping: store.iconDraft)
    }

    private var iconGrid: some View {
        LazyVGrid(columns: iconColumns, spacing: .space8) {
            ForEach(Array(iconNames.enumerated()), id: \.element) { index, name in
                Button {
                    store.send(.iconSelected(name))
                } label: {
                    FavoriteIcon.symbol(for: name)
                        .resizable().scaledToFit()
                        .symbolVariant(store.iconVariant)
                        .foregroundStyle(store.iconDraft == name ? store.tint : Color.secondaryDS)
                        .frame(width: Metrics.iconGlyph, height: Metrics.iconGlyph)
                        .frame(width: Metrics.iconCell, height: Metrics.iconCell)
                        .background(
                            RoundedRectangle(cornerRadius: .radiusControl)
                                .strokeBorder(
                                    store.tint,
                                    lineWidth: store.iconDraft == name
                                        ? Metrics.selectionLineWidth
                                        : 0
                                )
                        )
                }
                .buttonStyle(DSPressableButtonStyle())
                .accessibilityLabel(L10n.Favorites.iconPosition(index + 1, iconNames.count))
                .accessibilityAddTraits(store.iconDraft == name ? .isSelected : [])
            }
        }
    }
}

extension FavoriteEditFeature.State {
    var tint: Color {
        FavoriteColor.resolve(colorDraft) ?? .accent
    }

    var iconVariant: SymbolVariants {
        iconStyleDraft.symbolVariant
    }

    var nameErrorText: String? {
        switch nameError {
        case .empty: L10n.Favorites.editNameErrorEmpty
        case nil: nil
        }
    }
}

extension FavoriteEditFeature.IconStyle {
    var title: String {
        switch self {
        case .outline: L10n.Favorites.editIconOutline
        case .solid: L10n.Favorites.editIconSolid
        }
    }
}

@MainActor
func favoriteEditPreview(
    icon: String = "outline:BriefcaseIcon",
    color: String? = "#009cff",
    _ mutate: @Sendable (inout FavoriteEditFeature.State) -> Void = { _ in }
) -> some View {
    var state = FavoriteEditFeature.State(
        serverURL: SampleServer.cloudURL,
        favorite: Favorite(
            id: "f1", path: "Documents/Projects", label: SampleName.projects,
            icon: icon, color: color, position: 0, createdAt: Date(), updatedAt: Date()
        )
    )
    mutate(&state)
    return Color.clear.sheet(isPresented: .constant(true)) {
        FavoriteEditSheet(store: Store(initialState: state) { FavoriteEditFeature() }, onClose: {})
    }
}

private extension FavoriteEditFeature.IconStyle {
    var symbolVariant: SymbolVariants {
        switch self {
        case .solid: .fill
        case .outline: .none
        }
    }
}

#Preview("Outline") { favoriteEditPreview() }

#Preview("Solid weight") { favoriteEditPreview(icon: "solid:StarIcon", color: "#ff5e5a") }

#Preview("No colour") { favoriteEditPreview(color: nil) }

#Preview("Empty name") { favoriteEditPreview { $0.nameDraft = "" } }

#Preview("Save error") {
    favoriteEditPreview {
        $0.phase = .failed("Couldn't reach the server. Check your connection and try again.")
    }
}

#Preview("Icon picker") { favoriteEditPreview { $0.page = .iconPicker } }
