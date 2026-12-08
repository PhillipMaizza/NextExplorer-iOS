import CoreModels
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

@MainActor
struct InspectorSharedLinksTests {
    private func share(_ id: String, space: String, path: String) -> Share {
        Share(
            id: id, shareToken: id, ownerId: "u1", sourcePath: path, sourceSpace: space, isDirectory: true,
            accessMode: .readonly, sharingType: .anyone, hasPassword: false,
            createdAt: MockDate.date, updatedAt: MockDate.date
        )
    }

    @Test
    func aFolderInMyFilesShowsItsOwnLinksAndAVolumeFolderItsOwn() {
        let all = [
            share(TestValue.mine, space: TestPath.personalSpace, path: "QA mine"),
            share("volume", space: "volume", path: "/Files/QA mine/"),
        ]
        let personal = FileItem(
            name: "QA mine",
            path: TestPath.personalSpace,
            dateModified: MockDate.date,
            size: 0,
            kind: FileItem.directoryKind
        )
        let onVolume = FileItem(
            name: "QA mine",
            path: TestFolder.files,
            dateModified: MockDate.date,
            size: 0,
            kind: FileItem.directoryKind
        )

        #expect(InspectorSharedLinks.links(all, for: personal)?.map(\.id) == [TestValue.mine])
        #expect(InspectorSharedLinks.links(all, for: onVolume)?.map(\.id) == ["volume"])
    }
}
