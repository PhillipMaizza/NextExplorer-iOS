import CoreModels
@testable import FilesClient
import Foundation
import Testing
import TestUtils

@Suite("Offline file store on disk, wiping and listings")
struct OfflineFileStoreDiskListingTests: OfflineFileStoreDiskSupport {
    @Test
    func removingTheCurrentAccountWipesItsFilesManifestAndFlagsButNotAnotherAccounts() throws {
        let scope = makeScope()
        let other = makeScope()
        let store = OfflineFileStore.liveValue
        defer {
            store.removeAccount(scope)
            store.removeAccount(other)
        }
        let mine = try seed(TestFile.aText, in: TestFolder.docs, bytes: 3, scope: scope)
        let theirs = try seed(TestFile.aText, in: TestFolder.docs, bytes: 4, scope: other)
        let pinned = store.pinned(to: scope)
        pinned.setPinnedRoots([root(TestFolder.docs)])
        pinned.setInterrupted(true)
        store.pinned(to: other).setPinnedRoots([root(TestFolder.docs)])

        pinned.removeCurrentAccount()

        #expect(pinned.localURL(mine) == nil)
        #expect(pinned.pinnedRoots().isEmpty)
        #expect(!pinned.wasInterrupted())
        #expect(pinned.totalSizeBytes() == 0)
        #expect(store.pinned(to: other).localURL(theirs) != nil)
        #expect(store.pinned(to: other).pinnedRoots() == [root(TestFolder.docs)])
    }

    // MARK: kept listings

    private func listing(_ path: String) -> CachedDirectory {
        CachedDirectory(
            path: path,
            items: [FileItem(
                name: TestFile.aText,
                path: path,
                dateModified: MockDate.date,
                size: 1,
                kind: TestKind.text
            )],
            access: FileAccess(
                canRead: true, canWrite: false, canUpload: false,
                canDelete: false, canShare: false, canDownload: true
            ),
            fetchedAt: MockDate.date
        )
    }

    @Test
    func aKeptListingReadsBackAndStaysWithinItsOwnAccount() {
        let scope = makeScope()
        let otherScope = makeScope() + "-other"
        let store = OfflineFileStore.liveValue
        defer {
            store.removeAccount(scope)
            store.removeAccount(otherScope)
        }
        let kept = listing(TestFolder.docs)

        store.pinned(to: scope).saveListing(kept)

        #expect(store.pinned(to: scope).listing(TestFolder.docs) == kept)
        #expect(store.pinned(to: scope).listing(OfflineDiskConstants.docsSub) == nil)
        #expect(store.pinned(to: otherScope).listing(TestFolder.docs) == nil)
    }

    @Test
    func unpinningARootDropsItsKeptListingsAndKeepsAnotherRootsListing() {
        let scope = makeScope()
        let store = OfflineFileStore.liveValue.pinned(to: scope)
        defer { OfflineFileStore.liveValue.removeAccount(scope) }
        store.setPinnedRoots([root(TestFolder.docs), root(OfflineDiskConstants.docsSibling)])
        store.saveListing(listing(TestFolder.docs))
        store.saveListing(listing(OfflineDiskConstants.docsSub))
        store.saveListing(listing(OfflineDiskConstants.docsSibling))

        store.removeRoot(TestFolder.docs)

        #expect(store.listing(TestFolder.docs) == nil)
        #expect(store.listing(OfflineDiskConstants.docsSub) == nil, "A subfolder goes with the root that covered it")
        #expect(store.listing(OfflineDiskConstants.docsSibling) == listing(OfflineDiskConstants.docsSibling))
    }

    @Test
    func reconcileDropsAListingNoPinnedRootCovers() {
        let scope = makeScope()
        let store = OfflineFileStore.liveValue.pinned(to: scope)
        defer { OfflineFileStore.liveValue.removeAccount(scope) }
        store.setPinnedRoots([root(TestFolder.docs)])
        store.saveListing(listing(TestFolder.docs))
        store.saveListing(listing(OfflineDiskConstants.docsSibling))

        store.reconcile()

        #expect(store.listing(TestFolder.docs) == listing(TestFolder.docs))
        #expect(store.listing(OfflineDiskConstants.docsSibling) == nil, "Docs2 is not under the pinned Docs")
    }

    // MARK: pinned copy metadata

    @Test
    func copyMetadataReadsBackWhatThePinnedFileWasSavedWith() throws {
        let scope = makeScope()
        let store = OfflineFileStore.liveValue.pinned(to: scope)
        defer { OfflineFileStore.liveValue.removeAccount(scope) }
        let item = try seed(TestFile.aText, in: TestFolder.docs, bytes: 3, scope: scope)

        #expect(store.copyMetadata(item.id) == OfflineCopyMetadata(dateModified: MockDate.date, size: 3))
        #expect(store.copyMetadata("\(TestFolder.docs)/missing.txt") == nil)
    }

    @Test
    func aPlaceholderItemTakesThePinnedCopysSizeAndDateSoItMatches() throws {
        let scope = makeScope()
        let store = OfflineFileStore.liveValue.pinned(to: scope)
        defer { OfflineFileStore.liveValue.removeAccount(scope) }
        let pinned = try seed(TestFile.aText, in: TestFolder.docs, bytes: 3, scope: scope)
        let hit = FileItem(
            name: pinned.name, path: pinned.path, dateModified: MockDate.date.addingTimeInterval(500),
            size: 0, kind: TestKind.text
        )
        #expect(store.localURL(hit) == nil, "A search hit knows no size or date, so it misses the strict match")

        let resolved = store.matchingPinnedCopy(hit)

        #expect(resolved == pinned)
        #expect(store.localURL(resolved) != nil)
    }

    @Test(arguments: [nil, "access", "volume"])
    func aPinnedCopyMatchKeepsTheItemsAccessRule(rule: String?) throws {
        let scope = makeScope()
        let store = OfflineFileStore.liveValue.pinned(to: scope)
        defer { OfflineFileStore.liveValue.removeAccount(scope) }
        let pinned = try seed(TestFile.aText, in: TestFolder.docs, bytes: 3, scope: scope)
        let hit = FileItem(
            name: pinned.name, path: pinned.path, dateModified: MockDate.date.addingTimeInterval(500),
            size: 0, kind: TestKind.text, readOnly: rule
        )

        #expect(store.matchingPinnedCopy(hit).readOnly == rule)
    }

    @Test
    func anItemWithNoPinnedCopyOrAFolderIsLeftAsItIs() {
        let scope = makeScope()
        let store = OfflineFileStore.liveValue.pinned(to: scope)
        let file = FileItem(
            name: TestFile.bText, path: TestFolder.docs, dateModified: MockDate.date, size: 7, kind: TestKind.text
        )
        let folder = FileItem(
            name: OfflineDiskConstants.docsSub, path: "", dateModified: MockDate.date, size: 0,
            kind: FileItem.directoryKind
        )

        #expect(store.matchingPinnedCopy(file) == file)
        #expect(store.matchingPinnedCopy(folder) == folder)
    }
}
