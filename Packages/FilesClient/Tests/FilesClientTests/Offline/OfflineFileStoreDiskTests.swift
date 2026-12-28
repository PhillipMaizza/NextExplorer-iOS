import CoreModels
@testable import FilesClient
import Foundation
import Testing
import TestUtils

/// The durable offline store on disk, one unique account scope per test so nothing is shared and the process wide scope
/// is never touched.
/// `removeAll` is deliberately not exercised: it wipes every account's directory and would race the other suites.
@Suite("Offline file store on disk")
struct OfflineFileStoreDiskTests: OfflineFileStoreDiskSupport {
    @Test
    func totalSizeCountsOnlyTheDownloadedFilesNotTheSidecars() throws {
        let scope = makeScope()
        let store = OfflineFileStore.liveValue
        defer { store.removeAccount(scope) }
        try seed(TestFile.aText, in: TestFolder.docs, bytes: 3, scope: scope)
        try seed(TestFile.bText, in: OfflineDiskConstants.docsSub, bytes: 5, scope: scope)

        #expect(store.pinned(to: scope).totalSizeBytes() == 8)
    }

    @Test
    func aSlotWithoutAPathSidecarIsNotCounted() throws {
        let scope = makeScope()
        let store = OfflineFileStore.liveValue
        defer { store.removeAccount(scope) }
        let item = FileItem(
            name: TestFile.aText,
            path: TestFolder.docs,
            dateModified: MockDate.date,
            size: 4,
            kind: TestKind.text
        )
        let slot = try #require(OfflineCache.slot(for: item, create: true, scope: scope))
        try FileManager.default.createDirectory(at: slot.directory, withIntermediateDirectories: true)
        try Data(repeating: 0x61, count: 4).write(to: slot.fileURL)

        #expect(store.pinned(to: scope).totalSizeBytes() == 0)
    }

    @Test("A pinned file reports the copy it was saved with, the same path pinned as a folder reports none")
    func rootUsageReportsTheKeptCopyOnlyForAFile() throws {
        let scope = makeScope()
        let store = OfflineFileStore.liveValue
        defer { store.removeAccount(scope) }
        let item = try seed(TestFile.aText, in: TestFolder.docs, bytes: 3, scope: scope)
        let pinned = store.pinned(to: scope)

        pinned.setPinnedRoots([root(item.id, isDirectory: false)])
        #expect(pinned.pinnedRootUsages().map(\.copy) == [OfflineCopyMetadata(dateModified: MockDate.date, size: 3)])

        pinned.setPinnedRoots([root(item.id, isDirectory: true)])
        #expect(pinned.pinnedRootUsages().map(\.copy) == [nil])
    }

    @Test
    func rootUsageSumsTheFilesBelowEachRootAndNotASiblingWithTheSamePrefix() throws {
        let scope = makeScope()
        let store = OfflineFileStore.liveValue
        defer { store.removeAccount(scope) }
        try seed(TestFile.aText, in: TestFolder.docs, bytes: 3, scope: scope)
        try seed(TestFile.bText, in: OfflineDiskConstants.docsSub, bytes: 5, scope: scope)
        try seed(TestFile.cText, in: TestFolder.docs2, bytes: 7, scope: scope)
        let pinned = store.pinned(to: scope)
        pinned.setPinnedRoots([root(TestFolder.docs), root(TestFolder.docs2), root(SampleName.photos)])

        let usages = pinned.pinnedRootUsages()

        #expect(usages.map(\.root.path) == [TestFolder.docs, TestFolder.docs2, SampleName.photos])
        #expect(usages.map(\.sizeBytes) == [8, 7, 0])
        #expect(usages.map(\.id) == [TestFolder.docs, TestFolder.docs2, SampleName.photos])
    }

    @Test
    func aPinnedFileRootIsSizedByItsOwnSlot() throws {
        let scope = makeScope()
        let store = OfflineFileStore.liveValue
        defer { store.removeAccount(scope) }
        try seed(TestFile.aText, in: TestFolder.docs, bytes: 3, scope: scope)
        try seed("ab.txt", in: TestFolder.docs, bytes: 9, scope: scope)
        let pinned = store.pinned(to: scope)
        pinned.setPinnedRoots([root(TestPath.docsAText, isDirectory: false)])

        #expect(pinned.pinnedRootUsages().map(\.sizeBytes) == [3])
    }

    // MARK: manifest

    @Test
    func pinnedRootsRoundTripInOrderAndAreReplacedWholesale() {
        let scope = makeScope()
        let store = OfflineFileStore.liveValue
        defer { store.removeAccount(scope) }
        let pinned = store.pinned(to: scope)
        let first = [root(TestFolder.docs), root(TestPath.docsAText, isDirectory: false)]

        pinned.setPinnedRoots(first)
        #expect(pinned.pinnedRoots() == first)

        pinned.setPinnedRoots([root(SampleName.photos)])
        #expect(pinned.pinnedRoots() == [root(SampleName.photos)])

        pinned.setPinnedRoots([])
        #expect(pinned.pinnedRoots().isEmpty)
    }

    @Test
    func aLegacyManifestOfBarePathsInfersFolderOrFileFromTheSlot() throws {
        let scope = makeScope()
        let store = OfflineFileStore.liveValue
        defer { store.removeAccount(scope) }
        try seed(TestFile.aText, in: TestFolder.docs, bytes: 3, scope: scope)
        let scopeDirectory = try #require(OfflineCache.scopeDirectory(create: true, scope: scope))
        try FilesClientFixture.offlineLegacyManifest.data()
            .write(to: scopeDirectory.appendingPathComponent(OfflineCache.manifestFileName))

        #expect(store.pinned(to: scope).pinnedRoots() == [
            root(TestPath.docsAText, isDirectory: false),
            root(TestFolder.docs),
        ])
    }

    @Test
    func aCorruptManifestWithNoFilesReadsAsNothingPinned() throws {
        let scope = makeScope()
        let store = OfflineFileStore.liveValue
        defer { store.removeAccount(scope) }
        let scopeDirectory = try #require(OfflineCache.scopeDirectory(create: true, scope: scope))
        try FilesClientFixture.offlineCorruptManifest.data()
            .write(to: scopeDirectory.appendingPathComponent(OfflineCache.manifestFileName))

        #expect(store.pinned(to: scope).pinnedRoots().isEmpty)
    }

    enum LostList: CaseIterable {
        case corrupt, unreadable, unwritable
    }

    @Test(
        "Files stay on the device when the list of pins is damaged, cannot be read or could not be written",
        arguments: LostList.allCases
    )
    func aLostListNeverCostsTheFiles(_ loss: LostList) throws {
        let scope = makeScope()
        let store = OfflineFileStore.liveValue
        defer { store.removeAccount(scope) }
        let kept = try seed(TestFile.aText, in: TestFolder.docs, bytes: 3, scope: scope)
        let pinned = store.pinned(to: scope)
        pinned.setPinnedRoots([root(TestFolder.docs)])
        OfflineManifestState.shared.flush()
        let list = try #require(OfflineCache.scopeDirectory(create: false, scope: scope))
            .appendingPathComponent(OfflineCache.manifestFileName)
        switch loss {
        case .corrupt:
            try FilesClientFixture.offlineCorruptManifest.data().write(to: list)
        case .unreadable:
            try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: list.path)
        case .unwritable:
            try FileManager.default.removeItem(at: list)
            try FileManager.default.createDirectory(
                at: list.appendingPathComponent(TestFolder.docs), withIntermediateDirectories: true
            )
            pinned.setPinnedRoots([root(TestFolder.docs), root(SampleName.photos)])
        }
        OfflineManifestState.shared.remove(scope: scope) {}

        pinned.reconcile()

        #expect(pinned.localURL(kept) != nil)
    }

    @Test("A rename on the server moves the kept copies and what is left out, so nothing is pruned or fetched again")
    func keptCopiesFollowARename() throws {
        let scope = makeScope()
        let store = OfflineFileStore.liveValue
        defer { store.removeAccount(scope) }
        let inFolder = try seed(TestFile.aText, in: TestFolder.docs, bytes: 3, scope: scope)
        let onItsOwn = try seed(TestFile.photo, in: SampleName.photos, bytes: 5, scope: scope)
        let pinned = store.pinned(to: scope)
        pinned.setPinnedRoots([
            OfflinePinnedRoot(path: TestFolder.docs, isDirectory: true, excludedPaths: [OfflineDiskConstants.docsSub]),
            root(onItsOwn.id, isDirectory: false),
        ])

        pinned.followMove(TestFolder.docs, TestFolder.docs2)
        pinned.followMove(onItsOwn.id, "\(SampleName.photos)/\(TestFile.cText)")
        pinned.reconcile()

        #expect(pinned.pinnedRoots() == [
            OfflinePinnedRoot(
                path: TestFolder.docs2, isDirectory: true, excludedPaths: ["\(TestFolder.docs2)/sub"]
            ),
            root("\(SampleName.photos)/\(TestFile.cText)", isDirectory: false),
        ])
        #expect(pinned.localURL(inFolder.changing(path: TestFolder.docs2)) != nil)
        #expect(pinned.localURL(onItsOwn.changing(name: TestFile.cText)) != nil)
        #expect(pinned.totalSizeBytes() == 8)
    }

    // MARK: reconcile and unpinning

    @Test
    func reconcileDropsSlotsNoPinnedRootCoversAndKeepsTheCoveredOnes() throws {
        let scope = makeScope()
        let store = OfflineFileStore.liveValue
        defer { store.removeAccount(scope) }
        let kept = try seed(TestFile.aText, in: TestFolder.docs, bytes: 3, scope: scope)
        let sibling = try seed(TestFile.cText, in: TestFolder.docs2, bytes: 7, scope: scope)
        let orphan = try seed(TestFile.photo, in: SampleName.photos, bytes: 5, scope: scope)
        let pinned = store.pinned(to: scope)
        pinned.setPinnedRoots([root(TestFolder.docs)])

        pinned.reconcile()

        #expect(pinned.localURL(kept) != nil)
        #expect(pinned.localURL(sibling) == nil)
        #expect(pinned.localURL(orphan) == nil)
        #expect(pinned.totalSizeBytes() == 3)
    }

    @Test
    func removeRootUnpinsItFreesItsFilesAndKeepsTheOtherRoots() throws {
        let scope = makeScope()
        let store = OfflineFileStore.liveValue
        defer { store.removeAccount(scope) }
        let removed = try seed(TestFile.aText, in: TestFolder.docs, bytes: 3, scope: scope)
        let kept = try seed(TestFile.cText, in: TestFolder.docs2, bytes: 7, scope: scope)
        let pinned = store.pinned(to: scope)
        pinned.setPinnedRoots([root(TestFolder.docs), root(TestFolder.docs2)])

        pinned.removeRoot(TestFolder.docs)

        #expect(pinned.pinnedRoots() == [root(TestFolder.docs2)])
        #expect(pinned.localURL(removed) == nil)
        #expect(pinned.localURL(kept) != nil)
    }

    @Test
    func removeRootKeepsFilesAnotherPinnedRootStillCovers() throws {
        let scope = makeScope()
        let store = OfflineFileStore.liveValue
        defer { store.removeAccount(scope) }
        let direct = try seed(TestFile.aText, in: TestFolder.docs, bytes: 3, scope: scope)
        let nested = try seed(TestFile.bText, in: OfflineDiskConstants.docsSub, bytes: 5, scope: scope)
        let pinned = store.pinned(to: scope)
        pinned.setPinnedRoots([root(TestFolder.docs), root(OfflineDiskConstants.docsSub)])

        pinned.removeRoot(TestFolder.docs)

        #expect(pinned.localURL(direct) == nil)
        #expect(pinned.localURL(nested) != nil)
        #expect(pinned.totalSizeBytes() == 5)
    }

    // MARK: freshness

    @Test
    func theStrictLookupRefusesAStaleCopyButTheLenientOneStillServesIt() throws {
        let scope = makeScope()
        let store = OfflineFileStore.liveValue
        defer { store.removeAccount(scope) }
        let item = try seed(TestFile.aText, in: TestFolder.docs, bytes: 3, scope: scope)
        let changedOnServer = FileItem(
            name: item.name, path: item.path, dateModified: item.dateModified,
            size: item.size + OfflineDiskConstants.staleSizeDelta, kind: item.kind
        )
        let pinned = store.pinned(to: scope)

        #expect(pinned.localURL(item) != nil)
        #expect(pinned.localURL(changedOnServer) == nil)
        #expect(pinned.localURLIgnoringStaleness(changedOnServer) == pinned.localURL(item))
        #expect(pinned.localFileSize(item.id) == 3)
    }

    @Test
    func downloadingAFileAgainReplacesTheEarlierCopyAndItsFreshnessMarker() throws {
        let scope = makeScope()
        let store = OfflineFileStore.liveValue
        defer { store.removeAccount(scope) }
        let first = try seed(TestFile.aText, in: TestFolder.docs, bytes: 3, scope: scope, modified: MockDate.date)
        let second = try seed(
            TestFile.aText,
            in: TestFolder.docs,
            bytes: 6,
            scope: scope,
            modified: MockDate.date.addingTimeInterval(60)
        )
        let pinned = store.pinned(to: scope)

        #expect(pinned.localURL(first) == nil)
        #expect(pinned.localURL(second) != nil)
        #expect(pinned.localFileSize(second.id) == 6)
        #expect(pinned.totalSizeBytes() == 6)
    }

    // MARK: flags

    @Test
    func theInterruptedMarkerIsSetClearedAndKeptPerAccount() {
        let scope = makeScope()
        let other = makeScope()
        let store = OfflineFileStore.liveValue
        defer {
            store.removeAccount(scope)
            store.removeAccount(other)
        }
        let pinned = store.pinned(to: scope)
        #expect(!pinned.wasInterrupted())

        pinned.setInterrupted(true)
        #expect(pinned.wasInterrupted())
        #expect(!store.pinned(to: other).wasInterrupted())

        pinned.setInterrupted(false)
        #expect(!pinned.wasInterrupted())

        pinned.setInterrupted(false)
        #expect(!pinned.wasInterrupted())
    }

    @Test
    func theLastAutoSyncTimeIsNilUntilSetThenRoundTripsPerAccount() {
        let scope = makeScope()
        let other = makeScope()
        let store = OfflineFileStore.liveValue
        defer {
            store.removeAccount(scope)
            store.removeAccount(other)
        }
        let pinned = store.pinned(to: scope)
        #expect(pinned.lastAutoSyncAt() == nil)

        pinned.setLastAutoSyncAt(MockDate.date)
        #expect(pinned.lastAutoSyncAt() == MockDate.date)
        #expect(store.pinned(to: other).lastAutoSyncAt() == nil)

        pinned.setLastAutoSyncAt(MockDate.date.addingTimeInterval(3_600))
        #expect(pinned.lastAutoSyncAt() == MockDate.date.addingTimeInterval(3_600))
    }

    // MARK: wiping
}
