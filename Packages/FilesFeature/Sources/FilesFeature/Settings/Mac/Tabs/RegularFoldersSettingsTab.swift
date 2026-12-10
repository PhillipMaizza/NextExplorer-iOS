import AppStorageKeys
import ComposableArchitecture
import DesignSystem
import Localization
import SwiftUI

private enum Metrics {
    static let pathIconSize: CGFloat = .iconSmall
}

struct RegularFoldersSettingsTab: View {
    var launchFolder: RegularLaunchFolderRow?

    @AppStorage(AppStorageKeys.defaultSortOption) private var defaultSortOption = BrowseFeature.SortOption.name
    @AppStorage(AppStorageKeys.defaultSortDirection) private var defaultSortDirection = BrowseFeature
        .SortDirection.ascending

    var body: some View {
        FormPage {
            VStack(alignment: .leading, spacing: .space8) {
                FormGroup(L10n.Settings.rowDefaultSort) {
                    FormRow(L10n.Settings.rowDefaultSort) {
                        DSPopup(
                            L10n.Settings.rowDefaultSort,
                            valueLabel: defaultSortOption.title,
                            selection: $defaultSortOption
                        ) {
                            ForEach(BrowseFeature.SortOption.allCases, id: \.self) { option in
                                Text(option.title).tag(option)
                            }
                        }
                    }
                    FormRow(L10n.Settings.rowSortOrder) {
                        DSPopup(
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
                FormFootnote(L10n.Settings.defaultSortFooter)
            }
            if let launchFolder {
                VStack(alignment: .leading, spacing: .space8) {
                    FormGroup(L10n.Settings.rowOpensAtLaunch) {
                        launchFolder
                    }
                    FormFootnote(launchFooter)
                }
            }
        }
    }
}

extension RegularFoldersSettingsTab {
    private var launchFooter: String {
        #if os(macOS)
            L10n.Settings.launchFolderFooterMac
        #else
            L10n.Settings.launchFolderFooterTouch
        #endif
    }

    init(store: StoreOf<SettingsFeature>) {
        self.init(launchFolder: RegularLaunchFolderRow(
            path: store.launchFolder,
            account: L10n.Settings.launchFolderAccount(store.user.username),
            onChoose: { store.send(.launchFolderChooseTapped) },
            onClear: { store.send(.launchFolderClearTapped) }
        ))
    }
}

struct RegularLaunchFolderRow: View {
    let path: String?
    let account: String
    let onChoose: () -> Void
    let onClear: () -> Void

    private var fullPath: String {
        path.map(LaunchFolder.crumbs(of:)) ?? L10n.Settings.launchFolderTopLevel
    }

    var body: some View {
        VStack(spacing: .zero) {
            FormRow {
                FormRowTitle(title: L10n.ShareUpload.folderLabel, subtitle: account)
            } control: {
                HStack(spacing: .space8) {
                    Button(L10n.MacSettings.choose, action: onChoose)
                        .buttonStyle(.regularDS(.secondary, size: .small))
                    if path != nil {
                        Button(L10n.Settings.launchFolderClear, action: onClear)
                            .buttonStyle(.regularDS(.secondary, size: .small))
                    }
                }
            }
            Button(action: onChoose) {
                HStack(spacing: .space8) {
                    IconKit.folder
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
                .background(Color.regularChrome, in: RoundedRectangle(cornerRadius: .radiusControl, style: .continuous))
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
    RegularFoldersSettingsTab(store: Store(initialState: .macPreview) { SettingsFeature() })
        .previewCanvas(.settingsPane)
}

#Preview("Folders, signed out") {
    RegularFoldersSettingsTab()
        .previewCanvas(.settingsPane)
}

#Preview("Opens at Launch, long path and top level") {
    FormPage {
        FormGroup(L10n.Settings.rowOpensAtLaunch) {
            RegularLaunchFolderRow(
                path: "Files/08 Nested Navigation/Level 1/Level 2/Level 3/Level 4",
                account: "For demo on this server",
                onChoose: {},
                onClear: {}
            )
            RegularLaunchFolderRow(path: nil, account: "For demo on this server", onChoose: {}, onClear: {})
        }
    }
    .previewCanvas(.settingsPane)
}
