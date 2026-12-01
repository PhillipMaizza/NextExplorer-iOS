@testable import AppFeature
import CoreModels
import FilesClient
import Foundation
import Testing
import TestUtils

/// The UI tests' in memory server: each folder keeps its own files, so moves, renames and copies
/// land where they are sent and can be undone.
struct MockFileTreeTests {
    private func item(_ name: String, in path: String, isFolder: Bool = false) -> FileItem {
        FileItem(
            name: name,
            path: path,
            dateModified: MockDate.date,
            size: isFolder ? 0 : 1,
            kind: isFolder ? FileItem.directoryKind : "txt"
        )
    }

    private var seed: [String: [FileItem]] {
        [
            "": [item(TestFolder.photos, in: "", isFolder: true), item(TestFile.notes, in: "")],
            TestFolder.documents: [
                item(TestFolder.photos, in: TestFolder.documents, isFolder: true),
                item(TestFile.notes, in: TestFolder.documents),
            ],
            "\(TestFolder.documents)/\(TestFolder.photos)": [],
        ]
    }

    @Test
    func aSeededFolderListsItsOwnChildren() {
        let tree = MockFileTree(seed: seed)
        #expect(tree.list(TestFolder.documents).map(\.id) == ["Documents/Photos", "Documents/notes.txt"])
        #expect(tree.list("Documents/Photos").isEmpty)
    }

    @Test
    func aFolderTheSeedNeverNamedListsNothing() {
        #expect(MockFileTree(seed: seed).list("Elsewhere").isEmpty)
    }

    @Test
    func theBrowseWorldListsEveryFolderItNamesWithNoNameTwice() {
        let world = MockBrowseTree.seed(now: MockDate.date)
        for (path, items) in world {
            #expect(Set(items.map(\.name)).count == items.count, "\(path) repeats a name")
            for folder in items where folder.isDirectory {
                #expect(world[folder.id] != nil, "\(folder.id) is listed but has no listing")
            }
        }
    }

    @Test
    func onlyTheTeamLibraryIsReadOnly() {
        let library = UITestFixture.Folder.teamLibrary.path
        #expect(!MockBrowseTree.access(for: library).canDelete)
        #expect(!MockBrowseTree.access(for: "\(library)/Sub").canWrite)
        #expect(MockBrowseTree.access(for: TestFolder.documents).canDelete)
        #expect(MockBrowseTree.access(for: "\(library) Copy").canWrite)
    }

    @Test
    func searchWalksEveryFolderBelowItsScope() {
        let tree = MockFileTree(seed: seed)
        #expect(tree.search("notes", under: "", contentMatches: []).items.map(\.id) == [
            TestFile.notes,
            "Documents/notes.txt",
        ])
        #expect(tree.search("notes", under: TestFolder.documents, contentMatches: []).items.map(\.id) == [
            "Documents/notes.txt",
        ])
    }

    @Test
    func aContentFixtureMatchesAnyPhraseAfterTheNameMatches() {
        let page = MockFileTree(seed: seed).search("photo", under: "", contentMatches: [TestFile.notes])
        #expect(page.items.map(\.id) == [TestFolder.photos, "Documents/Photos", TestFile.notes, "Documents/notes.txt"])
        #expect(page.items.map(\.matchKind) == [.name, .name, .contents, .contents])
    }

    @Test
    func aFolderTotalsEverythingBelowItAndAFileReportsItself() {
        let tree = MockFileTree(seed: seed)
        let root = tree.metadata(at: "").directory
        #expect(root?.totalSize == 2)
        #expect(root?.fileCount == 2)
        #expect(root?.dirCount == 2)
        #expect(tree.metadata(at: "Documents/notes.txt").directory == nil)
        #expect(tree.metadata(at: "Documents/notes.txt").size == 1)
    }

    @Test
    func aMadeFolderStartsEmptyAndAMoveIntoItLeavesTheSource() {
        let tree = MockFileTree(seed: seed)
        let reports = tree.createFolder(in: TestFolder.documents, named: TestFolder.reports)
        #expect(tree.list(reports.id).isEmpty)

        let notes = tree.list(TestFolder.documents)[1]
        let result = tree.transfer([notes], to: reports.id, operation: .move)

        #expect(result.items.map(\.to) == ["Documents/Reports/notes.txt"])
        #expect(!tree.list(TestFolder.documents).contains { $0.name == TestFile.notes })
        #expect(tree.list(reports.id).map(\.name) == [TestFile.notes])

        let moved = tree.list(reports.id)[0]
        _ = tree.transfer([moved], to: TestFolder.documents, operation: .move)
        #expect(tree.list(TestFolder.documents).contains { $0.id == "Documents/notes.txt" })
        #expect(tree.list(reports.id).isEmpty)
    }

    @Test
    func aMoveIntoAFolderNeverListedBeforeLandsThere() {
        let tree = MockFileTree(seed: seed)
        let notes = tree.list("")[1]
        _ = tree.transfer([notes], to: "Elsewhere", operation: .move)
        #expect(tree.list("Elsewhere").map(\.id) == ["Elsewhere/notes.txt"])
    }

    @Test
    func aTakenNameGetsAFreeOneAsTheServerKeepsBoth() {
        let tree = MockFileTree(seed: seed)
        let notes = tree.list("")[1]
        let result = tree.transfer([notes], to: TestFolder.documents, operation: .copy)

        #expect(result.items.map(\.to) == ["Documents/notes (2).txt"])
        #expect(tree.list("").contains { $0.id == TestFile.notes })
    }

    @Test
    func renamingAFolderCarriesWhatIsInside() {
        let tree = MockFileTree(seed: seed)
        let reports = tree.createFolder(in: TestFolder.documents, named: TestFolder.reports)
        let notes = tree.list(TestFolder.documents)[1]
        _ = tree.transfer([notes], to: reports.id, operation: .move)

        let renamed = tree.rename(reports, to: TestFolder.archive)

        #expect(tree.list(renamed.id).map(\.id) == ["Documents/Archive/notes.txt"])
    }

    @Test
    func deletingAFolderForgetsWhatWasInside() {
        let tree = MockFileTree(seed: seed)
        let reports = tree.createFolder(in: TestFolder.documents, named: TestFolder.reports)
        _ = tree.delete([reports], permanent: true)
        #expect(!tree.list(TestFolder.documents).contains { $0.name == TestFolder.reports })
        #expect(tree.list(reports.id).isEmpty)
        #expect(tree.trashListing().items.isEmpty)
    }

    @Test
    func aTrashedFolderComesBackWithWhatWasInsideUnderAFreeName() {
        let tree = MockFileTree(seed: seed)
        let reports = tree.createFolder(in: TestFolder.documents, named: TestFolder.reports)
        let notes = tree.createFolder(in: reports.id, named: "Notes")

        let outcome = tree.delete([reports], permanent: false)
        #expect(outcome.trashedCount == 1)
        let trashed = tree.trashListing().items
        #expect(trashed.map(\.name) == [TestFolder.reports])
        _ = tree.createFolder(in: TestFolder.documents, named: TestFolder.reports)

        let result = tree.restore(trashed.map(\.id))

        #expect(result.items.first?.restoredName == "\(TestFolder.reports) (2)")
        #expect(tree.list("\(TestFolder.documents)/\(TestFolder.reports) (2)").map(\.name) == [notes.name])
        #expect(tree.trashListing().items.isEmpty)
    }

    @Test
    func emptyingTheTrashCountsWhatWent() {
        let tree = MockFileTree(seed: seed)
        let reports = tree.createFolder(in: TestFolder.documents, named: TestFolder.reports)
        _ = tree.delete([reports], permanent: false)

        #expect(tree.emptyTrash() == TrashEmptySummary(purged: 1))
        #expect(tree.purge(["missing"]).items.first?.status == .notFound)
    }
}
