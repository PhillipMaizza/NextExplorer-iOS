@testable import FilesSettings
import Testing
import TestUtils

/// What the selection bar's Available Offline button does (add, remove, or stay disabled), and which
/// paths a removal takes off the device.
struct OfflineBulkActionTests {
    private enum Constants {
        static let first = "A"
        static let second = "B"
        static let tripsPhoto = TestPath.docsTripsPhoto
        static let docsPhoto = "Docs/a.jpg"
    }

    @Test
    func nothingSelectedDisablesTheButton() {
        let action = OfflineBulkAction.resolve(selectedIDs: [], offlineIDs: [Constants.first])

        #expect(action == nil)
    }

    @Test("The selection is added while anything in it is not offline yet, and removed once all of it is", arguments: [
        (Set<String>(), OfflineBulkAction.add),
        (Set([Constants.first]), .add),
        (Set([Constants.second]), .add),
        (Set([Constants.first, Constants.second]), .remove),
    ])
    func theActionFollowsWhatIsOffline(offlineIDs: Set<String>, expected: OfflineBulkAction) {
        let action = OfflineBulkAction.resolve(
            selectedIDs: [Constants.first, Constants.second],
            offlineIDs: offlineIDs
        )

        #expect(action == expected)
    }

    @Test("A pinned item and covered ones picked together each come off, in the order picked")
    func pinnedAndCoveredItemsEachComeOff() {
        let bPhoto = "\(TestPath.docsTrips)/\(TestFile.bPhoto)"
        let request = OfflineRemovalRequest.removing(
            [
                (path: Constants.docsPhoto, name: TestFile.aPhoto),
                (path: Constants.tripsPhoto, name: TestFile.aPhoto),
                (path: bPhoto, name: TestFile.bPhoto),
            ],
            pinnedPaths: [Constants.docsPhoto],
            coveringRoot: { _ in TestPath.docsTrips }
        )

        #expect(request == OfflineRemovalRequest(
            paths: [Constants.docsPhoto, Constants.tripsPhoto, bPhoto],
            names: [TestFile.aPhoto, TestFile.aPhoto, TestFile.bPhoto]
        ))
    }

    @Test("A folder picked with a file inside it comes off once, the file going with it")
    func aFolderAndItsFileComeOffOnce() {
        let request = OfflineRemovalRequest.removing(
            [
                (path: Constants.tripsPhoto, name: TestFile.aPhoto),
                (path: TestPath.docsTrips, name: TestFolder.trips),
            ],
            pinnedPaths: [TestPath.docsTrips],
            coveringRoot: { _ in nil }
        )

        #expect(request == OfflineRemovalRequest(paths: [TestPath.docsTrips], names: [TestFolder.trips]))
    }

    @Test("The same item picked twice is named once")
    func aDuplicateIsNamedOnce() {
        let request = OfflineRemovalRequest.removing(
            [(path: Constants.docsPhoto, name: TestFile.aPhoto), (path: Constants.docsPhoto, name: TestFile.aPhoto)],
            pinnedPaths: [Constants.docsPhoto],
            coveringRoot: { _ in nil }
        )

        #expect(request == OfflineRemovalRequest(paths: [Constants.docsPhoto], names: [TestFile.aPhoto]))
    }

    @Test("Nothing pinned and no pinned folder around leaves nothing to remove")
    func nothingRemovableGivesNoRequest() {
        let request = OfflineRemovalRequest.removing(
            [(path: Constants.docsPhoto, name: TestFile.aPhoto)],
            pinnedPaths: [],
            coveringRoot: { _ in nil }
        )

        #expect(request == nil)
    }
}
