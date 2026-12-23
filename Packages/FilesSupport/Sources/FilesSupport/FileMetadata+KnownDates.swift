import CoreModels
import Foundation
import Localization

public extension FileMetadata {
    struct KnownDate: Equatable, Sendable {
        public let title: String
        public let shortTitle: String
        public let date: Date
    }

    var knownDates: [KnownDate] {
        [
            KnownDate(title: L10n.FileInfo.rowDateModified, shortTitle: L10n.FileInfo.rowModified, date: dateModified),
            KnownDate(title: L10n.FileInfo.rowDateCreated, shortTitle: L10n.FileInfo.rowCreated, date: dateCreated),
        ].filter { $0.date != FileItem.unknownDate }
    }
}
