import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import Localization

extension TrashFeature {
    static func refreshFailed(_ error: FilesClientError, after previous: TrashNotice?) -> TrashNotice {
        .after(previous, title: L10n.Error.refreshFailed, reason: error.userMessage, kind: .failure)
    }

    static func notice(
        after result: Result<TrashActionResult, FilesClientError>,
        previous: TrashNotice?
    ) -> TrashNotice {
        switch result {
        case let .success(result):
            var lines: [String] = []
            if !result.succeeded.isEmpty {
                lines.append(L10n.Trash.deletedPermanently(result.succeeded.count))
            }
            if let failure = result.failed.first {
                lines.append(
                    result.failed.count == 1 && failure.name != nil
                        ? L10n.Trash.notDeletedNamed(failure.name ?? "")
                        : L10n.Trash.notDeleted(result.failed.count)
                )
                lines.append(failure.status.deleteReason)
            }
            return .after(
                previous,
                lines: lines,
                kind: result.succeeded.isEmpty ? .failure : (result.failed.isEmpty ? .success : .partial)
            )
        case let .failure(error):
            return .after(previous, title: L10n.Error.deleteFailed, reason: error.userMessage, kind: .failure)
        }
    }

    static func emptiedNotice(
        after result: Result<TrashActionResult, FilesClientError>,
        previous: TrashNotice?
    ) -> TrashNotice {
        switch result {
        case let .success(result):
            let purged = result.succeeded.count
            let leftBehind = result.failed.count { $0.status != .notFound && $0.status != .lost }
            var lines = [L10n.Trash.emptied(purged)]
            if leftBehind > 0 {
                lines.append(L10n.Trash.leftBehind(leftBehind))
            }
            return .after(
                previous,
                lines: lines,
                kind: leftBehind == 0 ? .success : (purged == 0 ? .failure : .partial)
            )
        case let .failure(error):
            return .after(previous, title: L10n.Error.emptyTrashFailed, reason: error.userMessage, kind: .failure)
        }
    }
}

extension [TrashItem] {
    var shareCount: Int {
        reduce(0) { $0 + $1.shareCount }
    }
}
