import DesignSystem
import Localization
import SwiftUI

public struct LaunchFolderOption {
    public let isLaunchFolder: Bool
    public let onToggle: () -> Void

    public init(isLaunchFolder: Bool, onToggle: @escaping () -> Void) {
        self.isLaunchFolder = isLaunchFolder
        self.onToggle = onToggle
    }
}

public enum LaunchFolderToggle {
    case add
    case remove

    public init(isLaunchFolder: Bool) {
        self = isLaunchFolder ? .remove : .add
    }

    public var title: String {
        switch self {
        case .add: L10n.Browse.actionOpenAtLaunch
        case .remove: L10n.Browse.actionStopOpeningAtLaunch
        }
    }

    public var icon: Image {
        switch self {
        case .add: IconKit.home
        case .remove: IconKit.homeFill
        }
    }
}
