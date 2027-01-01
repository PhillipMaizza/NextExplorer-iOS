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
        static let sectionSpacing: CGFloat = .space8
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

    struct PadViewModePicker: View {
        @AppStorage(AppStorageKeys.browseViewMode) private var viewModeRaw = FileListViewMode.list.rawValue

        var body: some View {
            Picker(selection: $viewModeRaw.animation(DSMotion.contentReveal)) {
                IconKit.listBullet.sized(.size20)
                    .accessibilityLabel(L10n.Select.listView)
                    .tag(FileListViewMode.list.rawValue)
                IconKit.squareGrid.sized(.size20)
                    .accessibilityLabel(L10n.Select.gridView)
                    .tag(FileListViewMode.grid.rawValue)
            } label: {
                Text(viewModeRaw == FileListViewMode.grid.rawValue ? L10n.Select.gridView : L10n.Select.listView)
            }
            .pickerStyle(.segmented)
            .fixedSize()
            .accessibilityIdentifier(AccessibilityIdentifiers.Browse.viewModeSwitch)
        }
    }

    struct PadGridSettingsButton: View {
        let onToggle: (UserPreferenceKey, Bool) -> Void
        @State private var isPresented = false

        var body: some View {
            Button {
                isPresented = true
            } label: {
                Label { Text(L10n.Grid.settingsButton) } icon: { IconKit.sliders }
            }
            .accessibilityIdentifier(AccessibilityIdentifiers.Browse.gridSettingsButton)
            .dsPopover(
                isPresented: $isPresented,
                attachmentAnchor: .point(.bottomTrailing),
                toolbarItemID: AccessibilityIdentifiers.Browse.gridSettingsButton
            ) {
                GridSettingsCard(onToggle: onToggle)
            }
        }
    }

    struct GridSettingsCard: View {
        let onToggle: (UserPreferenceKey, Bool) -> Void
        @Shared(.inMemory(UserPreferences.sharedKey)) private var preferences = UserPreferences()
        @AppStorage(AppStorageKeys.showFilenameExtensions) private var shouldShowFilenameExtensions = true

        var body: some View {
            VStack(alignment: .leading, spacing: Constants.spacing) {
                Text(L10n.Grid.settingsTitle)
                    .type(.body2(.semibold), style: .primaryOnSurface)
                VStack(alignment: .leading, spacing: Constants.sectionSpacing) {
                    DSFieldLabel(L10n.Grid.sizeTitle)
                    GridSizeTiles()
                }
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
