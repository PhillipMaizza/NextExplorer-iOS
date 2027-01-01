import CoreModels
import Foundation
import TestUtils

public enum ReceivedShareFixtures {
    public static let token = "e8B5cREF5E"
    public static let folderName = "OnlyImg"
    public static let fileName = "secret.txt"
    public static let shareRoot = "share/\(token)"

    public static func received(
        id: String = "r1",
        isDirectory: Bool = true,
        isDownloadAllowed: Bool = true,
        expiresAt: Date? = nil
    ) -> Share {
        Share(
            id: id,
            shareToken: token,
            ownerId: TestValue.other,
            sourceName: isDirectory ? folderName : fileName,
            isDirectory: isDirectory,
            accessMode: .readonly,
            sharingType: .users,
            hasPassword: false,
            permissions: SharePermissions(canDownload: isDownloadAllowed),
            expiresAt: expiresAt,
            label: "TO-ME",
            createdAt: MockDate.date,
            updatedAt: MockDate.date
        )
    }

    public static func ownFolder() -> Share {
        Share(
            id: "o1",
            shareToken: token,
            ownerId: "me",
            sourcePath: folderName,
            sourceSpace: TestPath.personalSpace,
            isDirectory: true,
            accessMode: .readonly,
            sharingType: .anyone,
            hasPassword: false,
            createdAt: MockDate.date,
            updatedAt: MockDate.date
        )
    }
}
