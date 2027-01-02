import CoreModels
import Dependencies
@testable import FilesClient
import Foundation
import NetworkClient
import Testing
import TestUtils

/// Preview, thumbnail and preview cache behavior through `FilesClient.live` against a stubbed `URLSession`. Nested in
/// `FilesClientLiveTests` so it inherits `.serialized`: every live client suite shares
/// `StubURLProtocol`'s statics.
extension FilesClientLiveTests {
    struct FilesClientPreviewTests: FilesClientLiveHarness {
        /// A distinct name per call (`UUID` suffixed) keeps each test's cache slot
        /// (`Library/Caches/PreviewCache/<item.id>`) isolated from every other test and from any
        /// prior run: the cache is real, persistent disk state, not reset between test runs.
        func uniquePreviewItem(name: String, path: String = "", kind: String = "txt") -> FileItem {
            let uniqueName = "\(TestID.name())-\(name)"
            return FileItem(name: uniqueName, path: path, dateModified: MockDate.date, size: 0, kind: kind)
        }

        @Test
        func previewFileLowPriorityFetchesFromPreviewThenSharesTheCacheSlotWithPreviewFile() async throws {
            let item = FileItem(
                name: "\(TestID.name()).pdf", path: TestFolder.docs,
                dateModified: MockDate.date.addingTimeInterval(1), size: 3, kind: TestKind.pdf
            )
            stub(statusCode: 200, body: Data("PDF".utf8))
            let client = makeClient()

            StubURLProtocol.capturedRequest = nil
            let downloaded = try await client.previewFileLowPriority(serverURL, item)
            let requestURL = try #require(StubURLProtocol.capturedRequest?.url)
            #expect(requestURL.path.hasPrefix("/api/preview"))
            #expect(FileManager.default.fileExists(atPath: downloaded.path))
            defer { try? FileManager.default.removeItem(at: downloaded.deletingLastPathComponent()) }

            // Second low priority call: cache hit, no request.
            StubURLProtocol.capturedRequest = nil
            let again = try await client.previewFileLowPriority(serverURL, item)
            #expect(again == downloaded)
            #expect(StubURLProtocol.capturedRequest == nil)

            // The interactive path lands in the same slot, so tap to open reuses the download.
            StubURLProtocol.capturedRequest = nil
            let interactive = try await client.previewFile(serverURL, item)
            #expect(interactive == downloaded)
            #expect(StubURLProtocol.capturedRequest == nil)
        }

        @Test("Closing a preview while it downloads stops the transfer", .timeLimit(.minutes(1)))
        func closingAPreviewStopsItsDownload() async throws {
            let started = AsyncGate()
            let stopped = AsyncGate()
            var network = NetworkClient.live(protocolClasses: [StubURLProtocol.self])
            network.download = { _ in
                started.open()
                defer { stopped.open() }
                try await suspendUntilCancelled()
                throw CancellationError()
            }
            let service = FilesService(networkClient: network)
            let item = uniquePreviewItem(name: SampleName.reportPDF, kind: TestKind.pdf)
            let serverURL = serverURL

            let opening = Task { try await service.previewFile(serverURL: serverURL, item: item) }
            try await started.wait()
            opening.cancel()

            try await stopped.wait()
            await #expect(throws: FilesClientError.self) { try await opening.value }
        }

        @Test
        func thumbnailURLResolvesAStaticCachedPathAgainstTheServerURL() async throws {
            try stub(statusCode: 200, body: FilesClientFixture.previewThumbnailStaticPath.data())
            let url = try await makeClient().thumbnailURL(serverURL, Constants.vacationPhoto)
            #expect(url == URL(string: "\(TestHost.exampleURLString)/static/thumbnails/abc123.webp"))
        }

        @Test("The preview fallback path resolves, an empty thumbnail is none rather than an error", arguments: [
            (
                FilesClientFixture.previewThumbnailPreviewQuery,
                "\(TestHost.exampleURLString)/api/preview?path=Photos%2Fvacation.jpg" as String?
            ),
            (.previewThumbnailEmpty, nil),
        ])
        func thumbnailURLFollowsTheAnswer(fixture: FilesClientFixture, expected: String?) async throws {
            try stub(statusCode: 200, body: fixture.data())

            let url = try await makeClient().thumbnailURL(serverURL, Constants.vacationPhoto)

            #expect(url?.absoluteString == expected)
        }

        @Test
        func thumbnailURLThrowsPendingWhileTheServerStillMakesTheThumbnail() async throws {
            try stub(statusCode: 202, body: FilesClientFixture.previewThumbnailPending.data())
            await #expect(throws: ThumbnailPendingError(retryAfter: .milliseconds(1500))) {
                _ = try await makeClient().thumbnailURL(serverURL, Constants.vacationPhoto)
            }
        }

        @Test
        func thumbnailURLPercentEncodesEachPathSegment() async throws {
            try stub(statusCode: 200, body: FilesClientFixture.previewThumbnailEmpty.data())
            StubURLProtocol.capturedRequest = nil
            _ = try await makeClient().thumbnailURL(serverURL, "My Docs/#tag.jpg")
            let url = try #require(StubURLProtocol.capturedRequest?.url)
            #expect(url.pathComponents.contains("#tag.jpg"))
        }

        @Test
        func thumbnailURLMapsSessionExpiredOn401() async {
            stub(statusCode: 401, body: Data())
            await #expect(throws: FilesClientError.sessionExpired) {
                _ = try await makeClient().thumbnailURL(serverURL, Constants.vacationPhoto)
            }
        }

        @Test
        func previewFileWritesTheResponseBodyToALocalFileNamedAfterTheItem() async throws {
            let body = Data(TestValue.helloWorld.utf8)
            stub(statusCode: 200, body: body)
            let item = uniquePreviewItem(name: SampleName.notesText)

            let fileURL = try await makeClient().previewFile(serverURL, item)

            #expect(fileURL.lastPathComponent == item.name)
            #expect(try Data(contentsOf: fileURL) == body)
            try? FileManager.default.removeItem(at: fileURL.deletingLastPathComponent())
        }

        @Test
        func previewFileNamesRawImagesWithAJPEGExtensionSinceTheServerAlwaysConvertsThem() async throws {
            stub(statusCode: 200, body: Data("jpeg bytes".utf8))
            let item = uniquePreviewItem(name: "photo.nef", kind: TestKind.nef)

            let fileURL = try await makeClient().previewFile(serverURL, item)

            #expect(fileURL.lastPathComponent == "\(item.name).jpg")
            try? FileManager.default.removeItem(at: fileURL.deletingLastPathComponent())
        }

        @Test
        func previewFileSendsTheFullPathAsAQueryParameter() async throws {
            stub(statusCode: 200, body: Data())
            StubURLProtocol.capturedRequest = nil
            let item = uniquePreviewItem(name: SampleName.notesText, path: TestFolder.docs)

            let fileURL = try await makeClient().previewFile(serverURL, item)

            let url = try #require(StubURLProtocol.capturedRequest?.url)
            let queryItems = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            #expect(queryItems.contains(URLQueryItem(name: "path", value: "Docs/\(item.name)")))
            try? FileManager.default.removeItem(at: fileURL.deletingLastPathComponent())
        }

        @Test
        func previewFileReusesTheCachedFileForAnUnchangedItemWithoutHittingTheNetworkAgain() async throws {
            stub(statusCode: 200, body: Data(TestValue.first.utf8))
            let item = uniquePreviewItem(name: SampleName.notesText)
            let firstURL = try await makeClient().previewFile(serverURL, item)

            // A second stub with different content: if the cache weren't reused, the returned
            // file would contain "second" instead.
            stub(statusCode: 200, body: Data(TestValue.second.utf8))
            let secondURL = try await makeClient().previewFile(serverURL, item)

            #expect(firstURL == secondURL)
            #expect(try Data(contentsOf: secondURL) == Data(TestValue.first.utf8))
            try? FileManager.default.removeItem(at: firstURL.deletingLastPathComponent())
        }

        @Test
        func previewFileRedownloadsWhenDateModifiedChangesEvenAtTheSamePath() async throws {
            stub(statusCode: 200, body: Data(TestValue.first.utf8))
            let original = uniquePreviewItem(name: SampleName.notesText)
            let firstURL = try await makeClient().previewFile(serverURL, original)

            stub(statusCode: 200, body: Data(TestValue.second.utf8))
            let changed = FileItem(
                name: original.name, path: original.path,
                dateModified: original.dateModified.addingTimeInterval(60), size: original.size, kind: original.kind
            )
            let secondURL = try await makeClient().previewFile(serverURL, changed)

            #expect(firstURL == secondURL) // same cache slot (same item path)...
            #expect(try Data(contentsOf: secondURL) == Data(TestValue.second.utf8)) // ...but redownloaded
            try? FileManager.default.removeItem(at: firstURL.deletingLastPathComponent())
        }

        @Test
        func previewFileMapsForbiddenToAServerError() async {
            stub(statusCode: 403, body: Data())
            let item = uniquePreviewItem(name: TestFile.secretText)
            await #expect(throws: FilesClientError.forbidden(message: nil)) {
                _ = try await makeClient().previewFile(serverURL, item)
            }
        }

        @Test
        func previewFileKeepsATraversingServerNameInsideThePreviewCache() async throws {
            stub(statusCode: 200, body: Data(TestValue.payload.utf8))
            // A hostile directory listing returns a name that would climb out of the cache dir.
            let item = FileItem(
                name: "../../../../\(TestID.name())-escape.txt",
                path: "Docs/\(TestID.name())", dateModified: MockDate.date, size: 0, kind: TestKind.text
            )

            let fileURL = try await makeClient().previewFile(serverURL, item).standardizedFileURL
            defer { try? FileManager.default.removeItem(at: fileURL.deletingLastPathComponent()) }

            let cachesRoot = try FileManager.default
                .url(for: .cachesDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
                .appendingPathComponent("PreviewCache", isDirectory: true).standardizedFileURL
            #expect(fileURL.path.hasPrefix(cachesRoot.path + "/"))
            #expect(!fileURL.pathComponents.contains(".."))
            #expect(fileURL.lastPathComponent == TestFile.escapeText || fileURL.lastPathComponent
                .hasSuffix("-escape.txt"))
        }

        @Test
        func downloadRawFileKeepsATraversingServerNameInsideThePreviewCache() async throws {
            stub(statusCode: 200, body: Data(TestValue.payload.utf8))
            let item = FileItem(
                name: "../../../../\(TestID.name())-escape.bin",
                path: "Docs/\(TestID.name())", dateModified: MockDate.date, size: 0, kind: "bin"
            )

            let fileURL = try await makeClient().downloadRawFile(serverURL, item).standardizedFileURL
            defer { try? FileManager.default.removeItem(at: fileURL.deletingLastPathComponent()) }

            let cachesRoot = try FileManager.default
                .url(for: .cachesDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
                .appendingPathComponent("PreviewCache", isDirectory: true).standardizedFileURL
            #expect(fileURL.path.hasPrefix(cachesRoot.path + "/"))
            #expect(!fileURL.pathComponents.contains(".."))
        }

        @Test("Opening a cached file again makes it the newest, so the trim drops files nobody opens first")
        func aCacheHitCountsAsUse() async throws {
            stub(statusCode: 200, body: Data(TestValue.payload.utf8))
            let item = FileItem(
                name: TestFile.photo, path: TestID.name(), dateModified: MockDate.date, size: 0, kind: TestKind.jpeg
            )
            let client = makeClient()
            let fileURL = try await client.downloadRawFile(serverURL, item)
            let folder = fileURL.deletingLastPathComponent()
            defer { try? FileManager.default.removeItem(at: folder) }
            let meta = folder.appendingPathComponent(OfflineCache.metaSidecarName)
            try FileManager.default.setAttributes([.modificationDate: MockDate.date], ofItemAtPath: meta.path)

            _ = try await client.downloadRawFile(serverURL, item)

            let attributes = try FileManager.default.attributesOfItem(atPath: meta.path)
            let used = try #require(attributes[.modificationDate] as? Date)
            #expect(used.timeIntervalSince(MockDate.date) > .hour)
        }

        @Test
        func evictionNeverDeletesTheSlotItWasAskedToProtect() throws {
            let cachesRoot = FileManager.default.temporaryDirectory
                .appendingPathComponent("preview-protect-\(TestID.name())", isDirectory: true)
            let slot = cachesRoot.appendingPathComponent(CacheLayout.previewCacheName, isDirectory: true)
                .appendingPathComponent(FilesService.rawDownloadCacheNamespace, isDirectory: true)
                .appendingPathComponent(TestID.name(), isDirectory: true)
            try FileManager.default.createDirectory(at: slot, withIntermediateDirectories: true)
            let fileURL = slot.appendingPathComponent(TestFile.photo)
            FileManager.default.createFile(atPath: fileURL.path, contents: nil)
            let handle = try FileHandle(forWritingTo: fileURL)
            try handle.truncate(atOffset: UInt64(FilesService.previewCacheMaxBytes) + 1)
            try handle.close()
            defer { try? FileManager.default.removeItem(at: cachesRoot) }

            FilesService.evictPreviewCacheIfNeeded(protecting: slot, in: cachesRoot)
            #expect(
                FileManager.default.fileExists(atPath: fileURL.path),
                "the file just downloaded must survive even when it alone exceeds the budget"
            )

            FilesService.evictPreviewCacheIfNeeded(in: cachesRoot)
            #expect(!FileManager.default.fileExists(atPath: fileURL.path))
        }

        @Test("Rendered PDF pages and remembered thumbnail URLs count toward the cap and go oldest first")
        func evictionTrimsEveryFlatFolder() throws {
            let cachesRoot = FileManager.default.temporaryDirectory
                .appendingPathComponent("preview-evict-\(TestID.name())", isDirectory: true)
            defer { try? FileManager.default.removeItem(at: cachesRoot) }
            let previewRoot = cachesRoot.appendingPathComponent(CacheLayout.previewCacheName, isDirectory: true)
            let oldPage = previewRoot.appendingPathComponent(CacheLayout.pdfThumbnailsDirectoryName)
                .appendingPathComponent(Constants.oldPageName)
            let newRecord = previewRoot.appendingPathComponent(CacheLayout.thumbnailURLsDirectoryName)
                .appendingPathComponent(Constants.newRecordName)
            for file in [oldPage, newRecord] {
                try FileManager.default.createDirectory(
                    at: file.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                FileManager.default.createFile(atPath: file.path, contents: nil)
            }
            let handle = try FileHandle(forWritingTo: oldPage)
            try handle.truncate(atOffset: UInt64(FilesService.previewCacheMaxBytes) + 1)
            try handle.close()
            try FileManager.default.setAttributes([.modificationDate: MockDate.date], ofItemAtPath: oldPage.path)
            try FileManager.default.setAttributes(
                [.modificationDate: MockDate.date.addingTimeInterval(Constants.newerBy)],
                ofItemAtPath: newRecord.path
            )

            FilesService.evictPreviewCacheIfNeeded(in: cachesRoot)

            #expect(!FileManager.default.fileExists(atPath: oldPage.path))
            #expect(FileManager.default.fileExists(atPath: newRecord.path))
        }
    }
}

private enum Constants {
    static let vacationPhoto = "Photos/vacation.jpg"
    static let oldPageName = "page.jpg"
    static let newRecordName = "record.txt"
    static let newerBy: TimeInterval = 60
}
