import Foundation

public extension URL {
    func removeQuietly() {
        try? FileManager.default.removeItem(at: self)
    }
}
