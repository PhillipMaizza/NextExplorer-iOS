import ComposableArchitecture
import CoreGraphics
import CoreModels
@testable import FilesArchive
import FilesClient
import Foundation
import ImageIO
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct ArchivePreviewLoadingTests {
    private let archive = FileItem(
        name: TestFile.bundleZip,
        path: TestFolder.files,
        dateModified: MockDate.date,
        size: 0,
        kind: TestKind.archive
    )

    private func entry(_ name: String, size: Int64?, isEncrypted: Bool = false) -> ArchiveListingEntry {
        ArchiveListingEntry(path: name, name: name, isDirectory: false, size: size, isEncrypted: isEncrypted)
    }

    private func state(source: ArchiveBrowserFeature.Source = .server) -> ArchiveBrowserFeature.State {
        var state = ArchiveBrowserFeature.State(archive: archive, serverURL: TestHost.serverURL)
        state.source = source
        return state
    }

    @Test(arguments: [
        (TestFile.photo, ArchiveBrowserFeature.maxThumbnailEntryBytes, true),
        (TestFile.photo, ArchiveBrowserFeature.maxThumbnailEntryBytes + 1, false),
        ("vector.svg", 10, false),
        (SampleName.notesText, 10, false),
    ])
    func onlyAnImageUnderTheSizeLimitIsDownloadedForAThumbnail(name: String, size: Int64, wants: Bool) async {
        let downloads = LockIsolated<[String]>([])
        let store = TestStore(initialState: state()) {
            ArchiveBrowserFeature()
        } withDependencies: {
            $0.filesClient.downloadArchiveEntry = { _, _, entryPath in
                downloads.withValue { $0.append(entryPath) }
                throw FilesClientError.sessionExpired
            }
        }

        await store.send(.thumbnailRequested(entry(name, size: size)))
        if wants {
            await store.receive(\.thumbnailLoaded)
        }
        #expect(downloads.value == (wants ? [name] : []))
    }

    @Test("A thumbnail is never asked for before the archive source is known, or for an encrypted entry")
    func noThumbnailWithoutASourceOrForALockedEntry() async {
        let unresolved = TestStore(initialState: state(source: .unresolved)) { ArchiveBrowserFeature() }
        await unresolved.send(.thumbnailRequested(entry(TestFile.photo, size: 10)))
        let server = TestStore(initialState: state()) { ArchiveBrowserFeature() }
        await server.send(.thumbnailRequested(entry(TestFile.photo, size: 10, isEncrypted: true)))
    }

    @Test
    func anOpenedTextEntryIsReadIntoItsState() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name())
        defer { try? FileManager.default.removeItem(at: file) }
        try Data("# Title".utf8).write(to: file)
        var state = state()
        state.entry = .init(path: SampleName.notesText, phase: .loaded(file))
        let store = TestStore(initialState: state) { ArchiveBrowserFeature() }

        await store.send(.textRequested(rendersMarkdown: false))
        await store.receive(\.textResponse) { $0.entry?.text = .loaded(text: "# Title", markdownHTML: "") }
    }

    @Test("Try Again on a failed text entry reads it again")
    func retryingAFailedTextEntryReadsItAgain() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name())
        defer { try? FileManager.default.removeItem(at: file) }
        try Data("# Title".utf8).write(to: file)
        var state = state()
        state.entry = .init(path: SampleName.notesText, phase: .loaded(file), text: .failed)
        let store = TestStore(initialState: state) { ArchiveBrowserFeature() }

        await store.send(.textRetryButtonTapped(rendersMarkdown: false)) { $0.entry?.text = .loading }
        await store.receive(\.textResponse) { $0.entry?.text = .loaded(text: "# Title", markdownHTML: "") }
    }

    @Test
    func markdownIsRenderedOnlyWhenAsked() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name())
        defer { try? FileManager.default.removeItem(at: file) }
        try Data("# Title".utf8).write(to: file)

        guard case let .loaded(_, rendered) = ArchiveBrowserFeature.text(at: file, rendersMarkdown: true),
              case let .loaded(_, plain) = ArchiveBrowserFeature.text(at: file, rendersMarkdown: false)
        else {
            Issue.record("the text did not load")
            return
        }
        #expect(rendered.contains("<h1"))
        #expect(plain.isEmpty)
    }

    @Test("A text entry is read only up to the preview limit")
    func aHugeTextEntryIsTruncated() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name())
        defer { try? FileManager.default.removeItem(at: file) }
        try Data(repeating: UInt8(ascii: "a"), count: ArchiveBrowserFeature.maxTextPreviewBytes + 1).write(to: file)

        let text = ArchiveBrowserFeature.text(at: file, rendersMarkdown: false)

        #expect(text == .loaded(
            text: String(repeating: "a", count: ArchiveBrowserFeature.maxTextPreviewBytes),
            markdownHTML: ""
        ))
    }

    @Test("A text entry that cannot be read fails, and an answer for a closed entry is dropped")
    func unreadableAndStaleTextAnswers() async {
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name())
        #expect(ArchiveBrowserFeature.text(at: missing, rendersMarkdown: false) == .failed)

        var state = state()
        state.entry = .init(path: SampleName.notesText, phase: .loaded(missing))
        let store = TestStore(initialState: state) { ArchiveBrowserFeature() }
        await store.send(.textResponse(path: TestFile.photo, .failed))
    }

    @Test("Closing the browser removes its scratch folder")
    func closingRemovesTheScratchFolder() async {
        let ownArchive = FileItem(
            name: TestID.name(),
            path: TestFolder.files,
            dateModified: MockDate.date,
            size: 0,
            kind: TestKind.archive
        )
        let scratch = ArchiveBrowserFeature.scratchDirectory(for: ownArchive)
        let removed = LockIsolated<[URL]>([])
        let store = TestStore(
            initialState: ArchiveBrowserFeature.State(archive: ownArchive, serverURL: TestHost.serverURL)
        ) {
            ArchiveBrowserFeature()
        } withDependencies: {
            $0.sessionScratchStore.remove = { url in removed.withValue { $0.append(url) } }
        }

        await store.send(.closed).finish()

        #expect(removed.value == [scratch])
    }

    @Test("Closing the browser drops a thumbnail download still running")
    func closingDropsTheThumbnailInFlight() async {
        let gate = AsyncGate()
        let store = TestStore(initialState: state()) {
            ArchiveBrowserFeature()
        } withDependencies: {
            $0.sessionScratchStore.remove = { _ in }
            $0.filesClient.downloadArchiveEntry = { _, _, _ in
                try await gate.wait()
                throw FilesClientError.sessionExpired
            }
        }

        await store.send(.thumbnailRequested(entry(TestFile.photo, size: 10)))
        await store.send(.closed)
        gate.open()
        await store.finish()
    }

    private static func eightPixelImage() -> CGImage {
        CGContext(
            data: nil, width: 8, height: 8, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!.makeImage()!
    }

    private static func eightPixelImage(filledWith fill: CGFloat) -> CGImage {
        let context = CGContext(
            data: nil, width: 8, height: 8, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.setFillColor(red: fill, green: fill, blue: fill, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        return context.makeImage()!
    }

    @Test("Two thumbnails are equal only when their pixels match, not just their size")
    func thumbnailsCompareByPixels() {
        let dark = ArchiveThumbnail(image: Self.eightPixelImage(filledWith: 0))
        let darkAgain = ArchiveThumbnail(image: Self.eightPixelImage(filledWith: 0))
        let light = ArchiveThumbnail(image: Self.eightPixelImage(filledWith: 1))

        #expect(dark == darkAgain)
        #expect(dark != light)
    }

    private func writePNG(to url: URL) throws {
        let image = Self.eightPixelImage()
        let destination = try #require(CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        #expect(CGImageDestinationFinalize(destination))
    }

    @Test("A downloaded image becomes the entry's thumbnail once, and asking again does not download it again")
    func aThumbnailIsStoredAndNotFetchedTwice() async throws {
        let downloads = LockIsolated(0)
        let pngName = TestFile.screenshot
        let png = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name())
        defer { try? FileManager.default.removeItem(at: png) }
        try writePNG(to: png)
        let photo = entry(pngName, size: 10)
        let store = TestStore(initialState: state()) {
            ArchiveBrowserFeature()
        } withDependencies: {
            $0.sessionScratchStore = .live()
            $0.filesClient.downloadArchiveEntry = { _, _, _ in
                downloads.withValue { $0 += 1 }
                let copy = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name())
                try FileManager.default.copyItem(at: png, to: copy)
                return copy
            }
        }

        await store.send(.thumbnailRequested(photo))
        await store
            .receive(\.thumbnailLoaded) {
                $0.thumbnails[pngName] = ArchiveThumbnail(image: Self.eightPixelImage())
                $0.thumbnailOrder = [pngName]
            }
        await store.send(.thumbnailRequested(photo))
        #expect(downloads.value == 1)
    }

    @Test("A folder of thousands of pictures keeps only the newest thumbnails in memory")
    func onlyTheNewestThumbnailsStay() {
        let store = Store(initialState: state()) { ArchiveBrowserFeature() }
        let image = ArchiveThumbnail(image: Self.eightPixelImage())
        for number in 0 ... 200 {
            store.send(.thumbnailLoaded(path: "\(number)", image))
        }
        #expect(store.thumbnails.count == 200)
        #expect(store.thumbnails["0"] == nil)
        #expect(store.thumbnails["200"] == image)
    }

    @Test("An entry nobody waits for any more is not unpacked")
    func aCancelledExtractionStopsBeforeUnpacking() async {
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name())
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            try await ArchiveReaderClient.liveValue.extract(missing, TestKind.archive, TestFile.photo, missing)
        }
        await #expect(throws: CancellationError.self) { try await task.value }
    }
}
