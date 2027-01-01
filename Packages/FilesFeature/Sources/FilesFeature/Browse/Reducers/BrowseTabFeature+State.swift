import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Foundation
import Localization

extension BrowseTabFeature.State {
    func isOpeningLaunchFolder(_ id: StackElementID) -> Bool {
        pendingLaunchFolder != nil && path[id: id]?.directoryPath == pendingLaunchFolder
    }

    var currentDirectoryPath: String {
        visibleFolder.directoryPath
    }

    var canGoBackFromScreen: Bool {
        trash != nil || canGoBack
    }

    var isInReceivedShare: Bool {
        path.first.map { PersonalSpace.receivedShareRoot(of: $0.directoryPath) != nil } ?? false
    }

    var isAtReceivedShareRoot: Bool {
        guard trash == nil, path.count == 1, let top = path.last else { return false }
        return PersonalSpace.receivedShareRoot(of: top.directoryPath) == top.directoryPath
    }

    var visibleFolder: BrowseFeature.State {
        path.last ?? root
    }

    var backDestinationPath: String {
        path.ids.dropLast().last.flatMap { path[id: $0]?.directoryPath } ?? root.directoryPath
    }

    var visibleInspector: BrowseTabFeature.VisibleInspector {
        BrowseTabFeature.VisibleInspector(
            screenID: path.ids.last,
            directoryPath: visibleFolder.directoryPath,
            isOpen: visibleFolder.isInspectorOpen
        )
    }

    mutating func reveal(_ reveal: BrowseReveal) {
        guard !BrowseNavigation.reveal(reveal, on: &path) else { return }
        root.reveal = reveal
    }
}
