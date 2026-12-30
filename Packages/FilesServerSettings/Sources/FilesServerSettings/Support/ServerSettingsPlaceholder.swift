import CoreModels
import FilesSupport
import Foundation

enum ServerSettingsPlaceholder {
    private static let nameLengths = [8, 12, 6, 10]
    private static let date = Date.distantPast.ISO8601Format()

    private static func rows<Row>(_ make: (String, String) -> Row) -> [Row] {
        nameLengths.enumerated().map { make(String($0.offset), SkeletonEntry.text($0.element)) }
    }

    static let rules = rows { AccessRule(id: $0, path: $1, isRecursive: true, permission: .readOnly) }
    static let users = rows { User(id: $0, username: $1, email: $1 + $1, roles: $0 == "0" ? [UserRole.admin] : []) }
    static let paths = [SkeletonEntry.text(nameLengths[1])]
    static let tokens = rows { APIToken(id: $0, name: $1, scope: .read, createdAt: date, lastUsedAt: date) }
    static let volumes = rows { UserVolume(id: $0, userId: "", label: $1, path: $1 + $1, accessMode: .readonly) }
    static let tools = [ServerProgram.ffmpeg, .ffprobe, .ripgrep, .sevenZip].map {
        ServerCapability(name: $0.rawValue, isAvailable: true, version: SkeletonEntry.text(nameLengths[2]))
    }

    static let files = rows { VersionedFile(id: $0, name: $1, folder: $1) }
    static let zones = rows { TrashZone(id: $0, name: $1) }
    static let activity = ActivityDay(
        day: .distantPast,
        events: rows { ActivityEvent(
            id: $0,
            at: date,
            action: $1,
            actor: $1,
            target: $1 + $1
        ) }
    )
}
