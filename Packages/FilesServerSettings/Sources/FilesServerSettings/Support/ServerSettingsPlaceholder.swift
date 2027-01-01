import CoreModels
import FilesSupport
import Foundation

enum ServerSettingsPlaceholder {
    private static let nameLengths = [8, 12, 6, 10]

    private static func rows<Row>(_ make: (String, String) -> Row) -> [Row] {
        nameLengths.enumerated().map { make(String($0.offset), SkeletonEntry.text($0.element)) }
    }

    static let rules = rows { AccessRule(id: $0, path: $1, isRecursive: true, permission: .readOnly) }
    static let users = rows { User(id: $0, username: $1, email: $1 + $1) }
    static let tokens = rows { APIToken(id: $0, name: $1, scope: .read, createdAt: "") }
    static let volumes = rows { UserVolume(id: $0, userId: "", label: $1, path: $1 + $1, accessMode: .readonly) }
    static let tools = rows { ServerCapability(name: $0 + $1, isAvailable: true) }
    static let files = rows { VersionedFile(id: $0, name: $1, folder: $1) }
    static let zones = rows { TrashZone(id: $0, name: $1) }
    static let activity = ActivityDay(
        day: .distantPast,
        events: rows { ActivityEvent(id: $0, at: "", action: $1, actor: $1, target: $1 + $1) }
    )
}
