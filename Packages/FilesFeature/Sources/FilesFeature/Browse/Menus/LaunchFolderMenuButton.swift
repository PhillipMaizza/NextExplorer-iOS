import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct LaunchFolderMenuButton: View {
    let store: StoreOf<BrowseFeature>
    let item: FileItem

    var body: some View {
        let toggle = LaunchFolderToggle(isLaunchFolder: store.launchFolder == item.id)
        Button {
            store.send(.launchFolderToggled(item))
        } label: {
            Label { Text(toggle.title) } icon: {
                // A bare SF Symbol draws larger than the SVG icons in the same row.
                toggle.icon.resizable().scaledToFit().frame(width: .iconXSmall, height: .iconXSmall)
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

enum LaunchFolderToggle {
    case add
    case remove

    init(isLaunchFolder: Bool) {
        self = isLaunchFolder ? .remove : .add
    }

    var title: String {
        switch self {
        case .add: L10n.Browse.actionOpenAtLaunch
        case .remove: L10n.Browse.actionStopOpeningAtLaunch
        }
    }

    var icon: Image {
        switch self {
        case .add: IconKit.home
        case .remove: IconKit.homeFill
        }
    }
}
