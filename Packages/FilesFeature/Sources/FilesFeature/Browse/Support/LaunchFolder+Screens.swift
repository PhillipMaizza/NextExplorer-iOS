import FilesSupport
import Foundation

extension LaunchFolder {
    static func screens(for path: String, serverURL: URL) -> [BrowseFeature.State] {
        folders(for: path).map {
            BrowseFeature.State(serverURL: serverURL, directoryPath: $0.path, title: $0.title)
        }
    }
}
