import Foundation

public extension FileManager {
    func placeAtFreeName(_ nextFree: () -> URL, place: (URL) throws -> Void) throws -> URL {
        var taken: URL?
        while true {
            let destination = nextFree()
            do {
                try place(destination)
                return destination
            } catch let error as CocoaError where error.code == .fileWriteFileExists && destination != taken {
                taken = destination
            }
        }
    }
}
