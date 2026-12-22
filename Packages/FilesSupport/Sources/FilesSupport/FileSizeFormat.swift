import CoreModels
import Foundation
import Localization

/// The one file size formatter every row, table, sheet and Settings pane shares, so sizes read
/// the same everywhere and the formatter is built once.
@MainActor
public enum FileSizeFormat {
    private static let formatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowsNonnumericFormatting = false
        return formatter
    }()

    public static func string(_ bytes: Int64) -> String {
        formatter.string(fromByteCount: bytes)
    }

    private static let threeDigitFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowsNonnumericFormatting = false
        formatter.isAdaptive = false
        return formatter
    }()

    public static func rounded(_ bytes: Int64) -> String {
        threeDigitFormatter.string(fromByteCount: bytes)
    }

    /// A file's size, or a folder's indexed size; a folder the server has not counted shows a placeholder.
    public static func string(for item: FileItem, folderSize: Int64?) -> String {
        guard item.isDirectory else { return string(item.size) }
        return folderSize.map { string($0) } ?? L10n.Browse.noValue
    }
}
