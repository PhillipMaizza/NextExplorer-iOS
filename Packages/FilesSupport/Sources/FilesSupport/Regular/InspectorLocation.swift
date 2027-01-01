import CoreModels
import DesignSystem
import Foundation
import Localization

public enum InspectorLocation {
    public static func parent(of item: FileItem) -> String {
        (item.id as NSString).deletingLastPathComponent
    }

    public static func title(parent: String) -> String {
        PersonalSpace.folderTitle(parent)
    }

    public static func trail(parent: String, shareNames: [String: String] = [:]) -> String {
        parent.isEmpty ? PersonalSpace.folderTitle(parent) : PersonalSpace.trail(parent, shareNames: shareNames)
    }
}
