@testable import CoreModels
import Foundation
import Testing
import TestUtils

struct VersionedFilesTests {
    @Test
    func aPageDecodesItsRowsTotalsAndVolumes() throws {
        let page = try CoreModelsFixture.versionedFilesPageWithRowsTotalsAndVolumes.decode(VersionedFilesPage.self)

        #expect(page.files.count == 2)
        #expect(page.files[0].folder == TestFolder.docs)
        #expect(page.files[0].zone?.kind == .volume)
        #expect(page.files[1].state == .orphaned)
        #expect(page.files[1].path == nil)
        #expect(page.files[1].zone?.kind == .personal)
        #expect(page.total == 52)
        #expect(page.totalVersions == 80)
        #expect(page.offset == 25)
        #expect(page.zones.map(\.name) == ["files"])
    }

    @Test
    func anUnknownStateAndZoneKindFallBackToLiveAndVolume() throws {
        let file = try CoreModelsFixture.versionedFilesUnknownStateAndZoneKind.decode(VersionedFile.self)

        #expect(file.state == .live)
        #expect(file.zone?.kind == .volume)
    }

    struct PagingCase {
        let total: Int
        let offset: Int
        let shown: Int
        let last: Int
        let hasNext: Bool
        let hasPrevious: Bool
    }

    @Test(arguments: [
        PagingCase(total: 0, offset: 0, shown: 0, last: 0, hasNext: false, hasPrevious: false),
        PagingCase(total: 52, offset: 0, shown: 25, last: 25, hasNext: true, hasPrevious: false),
        PagingCase(total: 52, offset: 25, shown: 25, last: 50, hasNext: true, hasPrevious: true),
        PagingCase(total: 52, offset: 50, shown: 2, last: 52, hasNext: false, hasPrevious: true),
        PagingCase(total: 10, offset: 0, shown: 10, last: 10, hasNext: false, hasPrevious: false),
    ])
    func theRangeAndPagingFlagsFollowTheOffset(_ paging: PagingCase) {
        let files = (0 ..< paging.shown).map { VersionedFile(id: "f\($0)", name: "n") }
        let page = VersionedFilesPage(files: files, total: paging.total, offset: paging.offset)

        #expect(page.lastShown == (paging.total == 0 ? 0 : paging.last))
        #expect(page.hasNext == paging.hasNext)
        #expect(page.hasPrevious == paging.hasPrevious)
    }

    @Test
    func theFirstShownIsOneBasedAndZeroWhenEmpty() {
        #expect(VersionedFilesPage().firstShown == 0)
        #expect(VersionedFilesPage(files: [VersionedFile(id: "a", name: "a")], total: 30, offset: 25).firstShown == 26)
    }

    @Test
    func aDetailDecodesItsVersionsAndTotal() throws {
        let detail = try CoreModelsFixture.versionedFilesDetailWithPinnedUnavailableVersion
            .decodeISO(VersionedFileDetail.self)

        #expect(detail.versions.map(\.id) == [TestETag.first])
        #expect(detail.versions.first?.isPinned == true)
        #expect(detail.versions.first?.isAvailable == false)
        #expect(detail.totalBytes == 100)
    }

    @Test
    func aDeletionReportsWhatWasDeletedAndWhatRemains() throws {
        let outcome = try CoreModelsFixture.versionedFilesDeletionWithRemaining.decode(VersionsDeletion.self)

        #expect(outcome == VersionsDeletion(deleted: 1, remaining: 4))
        #expect(try CoreModelsFixture.emptyObject.decode(VersionsDeletion.self) == VersionsDeletion())
    }

    @Test
    func aDeletionCountsTheVersionsTheServerCouldNotDelete() throws {
        let outcome = try CoreModelsFixture.versionedFilesDeletionWithFailures.decode(VersionsDeletion.self)

        #expect(outcome == VersionsDeletion(deleted: 2, remaining: 3, failed: 2))
    }

    @Test("Only a volume, a state or another order narrows the list, a search does not")
    func narrowedFilter() {
        #expect(!VersionedFilesFilter(query: TestFolder.docs).isNarrowed)
        #expect(VersionedFilesFilter(zoneID: TestFolder.docs).isNarrowed)
        #expect(VersionedFilesFilter(state: .orphaned).isNarrowed)
        #expect(VersionedFileSort.allCases.filter { VersionedFilesFilter(sort: $0).isNarrowed }
            == VersionedFileSort.allCases.filter { $0 != VersionedFilesFilter().sort })
    }
}
