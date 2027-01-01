#if os(iOS)
    import AppStorageKeys
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import Localization
    import NXTSwiftUI
    import SwiftUI

    private enum Constants {
        static let width: CGFloat = 340
        static let padding: CGFloat = .space16
        static let spacing: CGFloat = .space16
        static let toggleSpacing: CGFloat = .space12
    }

    public struct PadGridControls<SortControl: View> {
        public init(
            isGrid: Bool,
            onToggle: @escaping (UserPreferenceKey, Bool) -> Void,
            sort: SortControl? = nil
        ) {
            self.isGrid = isGrid

            self.onToggle = onToggle

            self.sort = sort
        }

        let isGrid: Bool
        let onToggle: (UserPreferenceKey, Bool) -> Void
        var sort: SortControl?
    }

    public extension PadGridControls where SortControl == EmptyView {
        init(
            isGrid: Bool,
            onToggle: @escaping (UserPreferenceKey, Bool) -> Void
        ) {
            self.init(isGrid: isGrid, onToggle: onToggle, sort: nil)
        }
    }

    struct PadMoreButton<SortControl: View>: View {
        let controls: PadGridControls<SortControl>
        let onSelect: (() -> Void)?
        let onShowInfo: (() -> Void)?
        @AppStorage(AppStorageKeys.browseViewMode) private var viewMode = FileListViewMode.list
        @State private var isGridSettingsShown = false

        var body: some View {
            Menu {
                if let onSelect {
                    Button(action: onSelect) {
                        Label { Text(L10n.Common.select) } icon: { IconKit.checkmark }
                    }
                }
                Picker(selection: $viewMode.animation(DSMotion.contentReveal)) {
                    Label { Text(L10n.Select.listView) } icon: { IconKit.listBullet }
                        .tag(FileListViewMode.list)
                    Label { Text(L10n.Select.gridView) } icon: { IconKit.squareGrid }
                        .tag(FileListViewMode.grid)
                } label: {
                    EmptyView()
                }
                .pickerStyle(.inline)
                if controls.isGrid {
                    Section {
                        controls.sort
                        Button { isGridSettingsShown = true } label: {
                            Label { Text(L10n.Grid.settingsButton) } icon: { IconKit.sliders }
                        }
                    }
                }
                if let onShowInfo {
                    Section {
                        Button(action: onShowInfo) {
                            Label { Text(L10n.EmptyGuide.showDetails) } icon: { IconKit.inspectorToggle }
                        }
                    }
                }
            } label: {
                Label { Text(L10n.Common.more) } icon: { IconKit.ellipsis }
            }
            .menuOrder(.fixed)
            .accessibilityIdentifier(AccessibilityIdentifiers.Browse.moreMenu)
            .dsPopover(
                isPresented: $isGridSettingsShown,
                attachmentAnchor: .point(.bottomTrailing),
                toolbarItemID: AccessibilityIdentifiers.Browse.moreMenu
            ) {
                GridSettingsCard(onToggle: controls.onToggle)
            }
        }
    }

    struct GridSettingsCard: View {
        let onToggle: (UserPreferenceKey, Bool) -> Void
        @Shared(.inMemory(UserPreferences.sharedKey)) private var preferences = UserPreferences()
        @AppStorage(AppStorageKeys.showFilenameExtensions) private var shouldShowFilenameExtensions = true

        var body: some View {
            VStack(alignment: .leading, spacing: Constants.spacing) {
                Text(L10n.Settings.rowThumbnailSize)
                    .type(.body2(.semibold), style: .primaryOnSurface)
                GridSizeTiles()
                Divider()
                VStack(alignment: .leading, spacing: Constants.toggleSpacing) {
                    preferenceToggle(L10n.Settings.toggleShowThumbnails, .showThumbnails)
                    Toggle(L10n.Settings.toggleShowExtensions, isOn: $shouldShowFilenameExtensions)
                    preferenceToggle(L10n.Settings.toggleShowHiddenFiles, .showHiddenFiles)
                }
                .type(.body2(.regular), style: .primaryOnSurface)
                .toggleStyle(.regularSwitch)
            }
            .padding(Constants.padding)
            .frame(width: Constants.width)
        }

        private func preferenceToggle(_ title: String, _ key: UserPreferenceKey) -> some View {
            DSValueToggle(title, isOn: preferences[key]) { onToggle(key, $0) }
        }
    }

    #Preview("Grid settings") {
        GridSettingsCard { _, _ in }
            .background(Color.regularCard)
    }

    #Preview("Grid settings, dark") {
        GridSettingsCard { _, _ in }
            .background(Color.regularCard)
            .preferredColorScheme(.dark)
    }
#endif
