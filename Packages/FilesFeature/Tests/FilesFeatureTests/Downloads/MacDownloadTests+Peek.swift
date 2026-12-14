import CoreModels
import FilesSupport
import FilesSupportTestSupport
#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import FilesClient
    @testable import FilesFeature
    import Foundation
    import Localization
    import NetworkClient
    import Testing
    import TestUtils

    extension MacDownloadTests {
        @Test("Peek summarizes archives, binaries, large downloads and large libvlc media unless saved offline")
        func peekSummarizesArchivesBinariesAndLargeDownloads() {
            let tooLarge = MacPeekContent.Kind.byteLimit + 1
            let archive = BrowseFixtures.file(TestFile.archive, kind: TestKind.archive, size: 10)
            let binary = BrowseFixtures.file("backup.7z", kind: TestKind.sevenZip, size: 10)
            let movie = BrowseFixtures.file(SampleName.clipMP4, kind: TestKind.video, size: tooLarge)
            let film = BrowseFixtures.file("film.mkv", kind: TestKind.mkv, size: tooLarge)
            let report = BrowseFixtures.file(SampleName.reportPDF, kind: TestKind.pdf, size: tooLarge)
            let folder = FileItem(
                name: TestFolder.docs, path: "", dateModified: MockDate.date, size: tooLarge,
                kind: FileItem.directoryKind
            )
            let photo = BrowseFixtures.file(TestFile.aPhoto, kind: TestKind.photo, size: 1_000)

            #expect(MacPeekContent.Kind(archive, isSavedOffline: false) == .summary)
            #expect(MacPeekContent.Kind(binary, isSavedOffline: false) == .summary)
            #expect(MacPeekContent.Kind(report, isSavedOffline: false) == .summary)
            #expect(MacPeekContent.Kind(report, isSavedOffline: true) == .document)
            #expect(MacPeekContent.Kind(movie, isSavedOffline: false) == .media)
            #expect(MacPeekContent.Kind(film, isSavedOffline: false) == .summary)
            #expect(MacPeekContent.Kind(film, isSavedOffline: true) == .media)
            #expect(MacPeekContent.Kind(folder, isSavedOffline: false) == .folder)
            #expect(MacPeekContent.Kind(photo, isSavedOffline: false) == .image)
        }

        @Test("A folder peek lists folders first, hides dot files and counts what it leaves out")
        func aFolderPeekListsFoldersFirstAndCountsWhatItLeavesOut() {
            let files = (1 ... MacPeekFolder.shownCount + 1).map {
                FileItem(name: "file \($0).txt", path: "", dateModified: MockDate.date, size: 1, kind: TestKind.text)
            }
            let folder = FileItem(
                name: TestFolder.docs,
                path: "",
                dateModified: MockDate.date,
                size: 0,
                kind: FileItem.directoryKind
            )
            let hidden = FileItem(name: TestFile.dotFile, path: "", dateModified: MockDate.date, size: 1, kind: "env")
            let shown = MacPeekFolder.visible(files.reversed() + [hidden, folder], showsHiddenFiles: false)

            #expect(shown.first == folder)
            #expect(shown.dropFirst().first?.name == "file 1.txt")
            #expect(!shown.contains(hidden))
            #expect(MacPeekFolder.summary(shown) == L10n.Browse.contentSummary(
                FolderContentSummary.text(for: shown) ?? "",
                L10n.FileInfo.moreSelected(shown.count - MacPeekFolder.shownCount)
            ))
        }
    }
#endif
