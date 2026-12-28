import Foundation

public extension FileManager {
    func moveItemWithoutReplacing(at source: URL, to destination: URL) throws {
        switch renameWithoutReplacing(source, to: destination) {
        case 0:
            return
        case EEXIST:
            throw CocoaError(.fileWriteFileExists)
        case EXDEV:
            try copyThenMoveWithoutReplacing(source, to: destination)
        default:
            try moveItem(at: source, to: destination)
        }
    }

    private func copyThenMoveWithoutReplacing(_ source: URL, to destination: URL) throws {
        let folder = try url(
            for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: destination, create: true
        )
        defer { folder.removeQuietly() }
        let staged = folder.appendingPathComponent(destination.lastPathComponent)
        try copyItem(at: source, to: staged)
        switch renameWithoutReplacing(staged, to: destination) {
        case 0:
            source.removeQuietly()
        case EEXIST:
            throw CocoaError(.fileWriteFileExists)
        default:
            try moveItem(at: staged, to: destination)
            source.removeQuietly()
        }
    }

    private func renameWithoutReplacing(_ source: URL, to destination: URL) -> Int32 {
        renamex_np(source.path, destination.path, UInt32(RENAME_EXCL)) == 0 ? 0 : errno
    }
}
