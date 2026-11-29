#if os(macOS)
    import AppStorageKeys
    import ComposableArchitecture
    import DesignSystem
    import Localization
    import SwiftUI

    private enum Metrics {
        static let pathIconSize: CGFloat = .iconSmall
    }

    struct MacFoldersSettingsTab: View {
        var launchFolder: MacLaunchFolderRow?

        @AppStorage(AppStorageKeys.defaultSortOption) private var defaultSortOption = BrowseFeature.SortOption.name
        @AppStorage(AppStorageKeys.defaultSortDirection) private var defaultSortDirection = BrowseFeature
            .SortDirection.ascending

        var body: some View {
            MacFormPage {
                VStack(alignment: .leading, spacing: .space8) {
                    MacFormGroup(L10n.Settings.rowDefaultSort) {
                        MacFormRow(L10n.Settings.rowDefaultSort) {
                            MacPopup(
                                L10n.Settings.rowDefaultSort,
                                valueLabel: defaultSortOption.title,
                                selection: $defaultSortOption
                            ) {
                                ForEach(BrowseFeature.SortOption.allCases, id: \.self) { option in
                                    Text(option.title).tag(option)
                                }
                            }
                        }
                        MacFormRow(L10n.Settings.rowSortOrder) {
                            MacPopup(
                                L10n.Settings.rowSortOrder,
                                valueLabel: defaultSortDirection.title,
                                selection: $defaultSortDirection
                            ) {
                                ForEach(BrowseFeature.SortDirection.allCases, id: \.self) { direction in
                                    Text(direction.title).tag(direction)
                                }
                            }
                        }
                    }
                    MacFormFootnote(L10n.Settings.defaultSortFooter)
                }
                if let launchFolder {
                    VStack(alignment: .leading, spacing: .space8) {
                        MacFormGroup(L10n.Settings.rowOpensAtLaunch) {
                            launchFolder
                        }
                        MacFormFootnote(L10n.Settings.launchFolderFooterMac)
                    }
                }
            }
        }
    }

    extension MacFoldersSettingsTab {
        init(store: StoreOf<SettingsFeature>) {
            self.init(launchFolder: MacLaunchFolderRow(
                path: store.launchFolder,
                account: L10n.Settings.launchFolderAccount(store.user.username),
                onChoose: { store.send(.launchFolderChooseTapped) },
                onClear: { store.send(.launchFolderClearTapped) }
            ))
        }
    }

    struct MacLaunchFolderRow: View {
        let path: String?
        let account: String
        let onChoose: () -> Void
        let onClear: () -> Void

        private var fullPath: String {
            path.map(LaunchFolder.crumbs(of:)) ?? L10n.Settings.launchFolderTopLevel
        }

        var body: some View {
            VStack(spacing: .zero) {
                MacFormRow {
                    MacFormRowTitle(title: L10n.ShareUpload.folderLabel, subtitle: account)
                } control: {
                    HStack(spacing: .space8) {
                        Button(L10n.MacSettings.choose, action: onChoose)
                            .buttonStyle(.macDS(.secondary, size: .small))
                        if path != nil {
                            Button(L10n.Settings.launchFolderClear, action: onClear)
                                .buttonStyle(.macDS(.secondary, size: .small))
                        }
                    }
                }
                Button(action: onChoose) {
                    HStack(spacing: .space8) {
                        IconKit.macFolder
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
                    .background(Color.macChrome, in: RoundedRectangle(cornerRadius: .radiusControl, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(fullPath)
                .accessibilityLabel(L10n.Settings.rowOpensAtLaunch)
                .accessibilityValue(fullPath)
                .padding(.horizontal, .space16)
                .padding(.bottom, .space12)
            }
        }
    }

    #Preview("Folders") {
        MacFoldersSettingsTab(store: Store(initialState: .macPreview) { SettingsFeature() })
            .previewCanvas(.settingsPane)
    }

    #Preview("Folders, signed out") {
        MacFoldersSettingsTab()
            .previewCanvas(.settingsPane)
    }

    #Preview("Opens at Launch, long path and top level") {
        MacFormPage {
            MacFormGroup(L10n.Settings.rowOpensAtLaunch) {
                MacLaunchFolderRow(
                    path: "Files/08 Nested Navigation/Level 1/Level 2/Level 3/Level 4",
                    account: "For demo on this server",
                    onChoose: {},
                    onClear: {}
                )
                MacLaunchFolderRow(path: nil, account: "For demo on this server", onChoose: {}, onClear: {})
            }
        }
        .previewCanvas(.settingsPane)
    }
#endif
