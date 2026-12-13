import CoreModels
import FilesSupport
import Foundation

extension FileInfoLoad {
    static func links(_ links: [Share]?, at itemID: String) -> [Share]? {
        let path = itemID.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return links?.filter { $0.browsePath == path }
    }
}
