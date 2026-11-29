#if os(macOS)
    import AppStorageKeys
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    private enum Metrics {
        static let pathIconSize: CGFloat = .iconSmall
        static let textSpacing: CGFloat = .space2
    }

    struct MacFoldersSettingsTab: View {
        let store: StoreOf<SettingsFeature>

        @AppStorage(AppStorageKeys.defaultSortOption) private var defaultSortOption = BrowseFeature.SortOption.name
        @AppStorage(AppStorageKeys.defaultSortDirection) private var defaultSortDirection = BrowseFeature
            .SortDirection.ascending

        var body: some View {
            MacSettingsPane {
                Section {
                    Picker(L10n.Settings.rowDefaultSort, selection: $defaultSortOption) {
                        ForEach(BrowseFeature.SortOption.allCases, id: \.self) { option in
                            Text(option.title).tag(option)
                        }
                    }
                    Picker(L10n.Settings.rowSortOrder, selection: $defaultSortDirection) {
                        ForEach(BrowseFeature.SortDirection.allCases, id: \.self) { direction in
                            Text(direction.title).tag(direction)
                        }
                    }
                } header: {
                    Text(L10n.Settings.rowDefaultSort)
                } footer: {
                    MacSectionFooter(L10n.Settings.defaultSortFooter)
                }
                Section {
                    MacLaunchFolderRow(
                        path: store.launchFolder,
                        account: L10n.Settings.launchFolderAccount(store.user.username),
                        onChoose: { store.send(.launchFolderChooseTapped) },
                        onClear: { store.send(.launchFolderClearTapped) }
                    )
                } header: {
                    Text(L10n.Settings.rowOpensAtLaunch)
                } footer: {
                    MacSectionFooter(L10n.Settings.launchFolderFooterMac)
                }
            }
        }
    }

    struct MacLaunchFolderRow: View {
        let path: String?
        let account: String
        let onChoose: () -> Void
        let onClear: () -> Void

        var body: some View {
            VStack(alignment: .leading, spacing: .space8) {
                HStack(spacing: .space8) {
                    VStack(alignment: .leading, spacing: Metrics.textSpacing) {
                        Text(L10n.ShareUpload.folderLabel)
                        Text(account)
                            .type(.body3(.regular), style: .secondary)
                    }
                    Spacer()
                    Button(L10n.MacSettings.choose, action: onChoose)
                    if path != nil {
                        Button(L10n.Settings.launchFolderClear, action: onClear)
                    }
                }
                Button(action: onChoose) {
                    HStack(spacing: .space8) {
                        IconKit.folderFill
                            .resizable()
                            .scaledToFit()
                            .foregroundStyle(Color.accent)
                            .frame(width: Metrics.pathIconSize, height: Metrics.pathIconSize)
                        Text(path.map(LaunchFolder.foldedCrumbs(of:)) ?? L10n.Settings.launchFolderTopLevel)
                            .type(.body2(.regular), style: .primaryOnSurface)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, .space12)
                    .padding(.vertical, .space8)
                    .background(.quaternary, in: RoundedRectangle(cornerRadius: .radiusControl, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(path.map(LaunchFolder.crumbs(of:)) ?? L10n.Settings.launchFolderTopLevel)
                .accessibilityLabel(L10n.Settings.rowOpensAtLaunch)
                .accessibilityValue(path.map(LaunchFolder.crumbs(of:)) ?? L10n.Settings.launchFolderTopLevel)
            }
        }
    }

    #Preview("Folders") {
        MacFoldersSettingsTab(store: Store(initialState: .macPreview) { SettingsFeature() })
            .previewCanvas(.settingsPane)
    }

    #Preview("Launch folder, long path and top level") {
        Form {
            MacLaunchFolderRow(
                path: "Files/08 Nested Navigation/Level 1/Level 2/Level 3/Level 4",
                account: "For demo on this server",
                onChoose: {},
                onClear: {}
            )
            MacLaunchFolderRow(path: nil, account: "For demo on this server", onChoose: {}, onClear: {})
        }
        .formStyle(.grouped)
        .frame(width: 560)
    }
#endif
