import FilesFeature
import FilesSettings

public extension AppFeature.State {
    var recentFolders: [String] {
        guard case let .authenticated(session) = destination else { return [] }
        return session.mainTab.recentFolders
    }

    var showsHiddenFiles: Bool {
        guard case let .authenticated(session) = destination else { return false }
        return session.mainTab.settings.preferences.shouldShowHiddenFiles
    }
}
