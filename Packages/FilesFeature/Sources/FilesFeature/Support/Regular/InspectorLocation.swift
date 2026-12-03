import CoreModels
import DesignSystem
import Foundation
import Localization

enum InspectorLocation {
    static func parent(of item: FileItem) -> String {
        (item.id as NSString).deletingLastPathComponent
    }

    static func title(parent: String) -> String {
        PersonalSpace.folderTitle(parent)
    }

    static func trail(parent: String, shareNames: [String: String] = [:]) -> String {
        parent.isEmpty ? PersonalSpace.folderTitle(parent) : PersonalSpace.trail(parent, shareNames: shareNames)
    }
}
