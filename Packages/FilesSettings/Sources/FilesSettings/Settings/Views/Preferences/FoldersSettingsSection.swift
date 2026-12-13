import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

private enum Constants {
    static let iconSize: CGFloat = .iconSmall
    static let chevronSize: CGFloat = .iconXSmall
    static let textSpacing: CGFloat = .space2
}

struct FoldersSettingsSection: View {
    let store: StoreOf<SettingsFeature>
    let filter: SettingsSearchFilter

    @AppStorage(AppStorageKeys.defaultSortOption) private var defaultSortOption = SortOption.name

    var body: some View {
        if filter.matches(L10n.Settings.rowDefaultSort) {
            Section {
                NavigationLink {
                    DefaultSortPickerView()
                } label: {
                    SettingsValueLabel(
                        title: L10n.Settings.rowDefaultSort,
                        value: defaultSortOption.title,
                        icon: IconKit.sort
                    )
                }
            } header: {
                FoldersSectionHeader(title: L10n.Settings.rowDefaultSort)
            } footer: {
                Text(L10n.Settings.defaultSortFooter)
            }
            .listRowBackground(Color.backgroundSecondary)
        }
        if filter.matches(L10n.Settings.rowOpensAtLaunch) {
            Section {
                LaunchFolderRow(path: store.launchFolder) {
                    store.send(.preferences(.launchFolderChooseButtonTapped))
                }
                if store.launchFolder != nil {
                    Button {
                        store.send(.preferences(.launchFolderClearButtonTapped), animation: DSMotion.listDiff)
                    } label: {
                        Text(L10n.Settings.launchFolderClear)
                            .type(.body2(.semibold), style: .link)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                FoldersSectionHeader(title: L10n.Settings.rowOpensAtLaunch)
            } footer: {
                Text(L10n.Settings.launchFolderFooter(store.user.username))
            }
            .listRowBackground(Color.backgroundSecondary)
        }
    }
}

private struct FoldersSectionHeader: View {
    let title: String

    var body: some View {
        DSFieldLabel(title)
            .accessibilityAddTraits(.isHeader)
    }
}

struct LaunchFolderRow: View {
    let path: String?
    let onChoose: () -> Void

    var body: some View {
        Button(action: onChoose) {
            HStack(spacing: .space12) {
                IconKit.home
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(Color.accent)
                    .frame(width: Constants.iconSize, height: Constants.iconSize)
                VStack(alignment: .leading, spacing: Constants.textSpacing) {
                    Text(path.map(LaunchFolder.name(of:)) ?? L10n.Settings.launchFolderTopLevel)
                        .type(.body2(.semibold), style: .primaryOnSurface)
                        .lineLimit(1)
                    if let path {
                        Text(LaunchFolder.foldedCrumbs(of: path))
                            .type(.body3(.regular), style: .secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                Spacer(minLength: .space8)
                IconKit.chevronRight
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(Color.tertiaryDS)
                    .frame(width: Constants.chevronSize, height: Constants.chevronSize)
            }
            .padding(.vertical, .space4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L10n.Settings.rowOpensAtLaunch)
        .accessibilityValue(path.map(LaunchFolder.crumbs(of:)) ?? L10n.Settings.launchFolderTopLevel)
    }
}

#Preview("Set, short path") {
    List {
        LaunchFolderRow(path: "Files/02 Videos") {}
    }
}

#Preview("Set, long path, dark") {
    List {
        LaunchFolderRow(path: "Files/08 Nested Navigation/Level 1/Level 2/Level 3/Level 4") {}
    }
    .preferredColorScheme(.dark)
}

#Preview("Top Level") {
    List {
        LaunchFolderRow(path: nil) {}
    }
}
