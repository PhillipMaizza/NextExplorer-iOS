import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import Localization

extension BrowseTabFeature {
    public enum FolderCommand: Equatable, Sendable {
        case cut
        case copy
        case paste(keepItemsAfterCopy: Bool)
        case delete
        case selectAll
        case closeInspector
    }

    struct VisibleInspector: Equatable {
        let screenID: StackElementID?
        let directoryPath: String
        let isOpen: Bool
    }
}
