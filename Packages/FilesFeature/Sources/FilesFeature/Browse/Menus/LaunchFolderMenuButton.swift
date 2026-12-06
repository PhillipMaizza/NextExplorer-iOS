import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct LaunchFolderMenuButton: View {
    let store: StoreOf<BrowseFeature>
    let item: FileItem

    var body: some View {
        let isLaunchFolder = store.launchFolder == item.id
        Button {
            store.send(.launchFolderToggled(item))
        } label: {
            Label {
                Text(isLaunchFolder ? L10n.Browse.actionStopOpeningAtLaunch : L10n.Browse.actionOpenAtLaunch)
            } icon: {
                isLaunchFolder ? IconKit.homeFill : IconKit.home
            }
        }
        .tint(.primaryDS)
    }
}

#Preview("Open at Launch") {
    Menu(SampleName.projects) {
        LaunchFolderMenuButton(
            store: Store(initialState: BrowseFeature.State(
                serverURL: URL(fileURLWithPath: "/"),
                directoryPath: "",
                title: "Files"
            )) { BrowseFeature() },
            item: FileItem(
                name: SampleName.projects,
                path: "",
                dateModified: .distantPast,
                size: 0,
                kind: FileItem.directoryKind
            )
        )
    }
    .padding()
    .background(Color.backgroundPrimary)
}
