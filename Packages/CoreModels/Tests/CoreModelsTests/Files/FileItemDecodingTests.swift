@testable import CoreModels
import Foundation
import Testing
import TestUtils

@Suite("FileItem decoding")
struct FileItemDecodingTests {
    @Test(
        "null or missing size does not prevent decoding",
        arguments: [CoreModelsFixture.fileItemSizeNull, .fileItemSizeMissing]
    )
    func unavailableSizeDefaultsToZero(fixture: CoreModelsFixture) throws {
        let item = try fixture.decode(FileItem.self)
        #expect(item.size == 0)
        #expect(item.id == "Home/outside-link")
    }

    @Test("error path: an invalid size type or a missing required field fails to decode", arguments: [
        CoreModelsFixture.fileItemSizeInvalidType,
        .fileItemMissingRequiredFields,
    ])
    func invalidItemThrows(_ fixture: CoreModelsFixture) throws {
        let data = try fixture.data()
        #expect(throws: DecodingError.self) {
            _ = try JSONDecoder().decode(FileItem.self, from: data)
        }
    }

    @Test("decodes a full directory listing entry")
    func decodesFullEntry() throws {
        let item = try CoreModelsFixture.fileItemDirectoryWithThumbnail.decode(FileItem.self)
        #expect(item.name == SampleName.photos)
        #expect(item.isDirectory == true)
        #expect(item.supportsThumbnail == true)
    }

    @Test("an item an access rule keeps read only says so, and keeps it through the cache")
    func readOnlyRoundTrips() throws {
        let plain = try CoreModelsFixture.fileItemMissingSupportsThumbnail.decode(FileItem.self)
        #expect(plain.readOnly == nil)
        let locked = FileItem(
            name: TestFolder.docs,
            path: "",
            dateModified: .distantPast,
            size: 0,
            kind: FileItem.directoryKind,
            readOnly: "access"
        )
        let decoded = try JSONDecoder().decode(FileItem.self, from: JSONEncoder().encode(locked))
        #expect(decoded.readOnly == "access")
    }

    @Test("edge case: missing supportsThumbnail defaults to false")
    func missingSupportsThumbnailDefaultsFalse() throws {
        let item = try CoreModelsFixture.fileItemMissingSupportsThumbnail.decode(FileItem.self)
        #expect(item.supportsThumbnail == false)
        #expect(item.isDirectory == false)
    }

    @Test("edge case: id joins path and name when path is non-empty")
    func idJoinsPathAndName() {
        let item = FileItem(
            name: "file.txt",
            path: TestPath.homeDocs,
            dateModified: MockDate.date,
            size: 0,
            kind: TestKind.text
        )
        #expect(item.id == "Home/Docs/file.txt")
    }

    @Test("edge case: id is just the name when path is empty (root level)")
    func idIsNameAtRoot() {
        let item = FileItem(
            name: "Volume",
            path: "",
            dateModified: MockDate.date,
            size: 0,
            kind: FileItem.directoryKind
        )
        #expect(item.id == "Volume")
    }

    @Test(
        "happy path: common video and audio kinds are streamable",
        arguments: [
            TestKind.video, TestKind.mov, TestKind.webm, TestKind.mp3, TestKind.m4a, TestKind.video.uppercased(),
        ]
    )
    func commonVideoAndAudioKindsAreStreamable(kind: String) {
        let item = FileItem(name: "clip.\(kind)", path: "", dateModified: MockDate.date, size: 0, kind: kind)
        #expect(item.isStreamableMedia)
    }

    @Test(
        "edge case: images, documents, and directories are not streamable",
        arguments: [
            TestKind.photo, TestKind.pdf, TestKind.text, FileItem.directoryKind,
        ]
    )
    func nonMediaKindsAreNotStreamable(kind: String) {
        let item = FileItem(name: "file", path: "", dateModified: MockDate.date, size: 0, kind: kind)
        #expect(!item.isStreamableMedia)
    }

    @Test(
        "happy path: images, RAW photos, and PDFs preview via download",
        arguments: [
            TestKind.photo, TestKind.png, TestKind.heic, TestKind.nef, TestKind.cr2, TestKind.pdf,
            TestKind.pdf.uppercased(),
        ]
    )
    func imagesRawAndPDFPreviewViaDownload(kind: String) {
        let item = FileItem(name: "file.\(kind)", path: "", dateModified: MockDate.date, size: 0, kind: kind)
        #expect(item.isPreviewableViaDownload)
    }

    @Test(
        "edge case: video, audio, text, and directories are not previewable via download",
        arguments: [
            TestKind.video, TestKind.mp3, TestKind.text, FileItem.directoryKind,
        ]
    )
    func nonDownloadPreviewableKinds(kind: String) {
        let item = FileItem(name: "file", path: "", dateModified: MockDate.date, size: 0, kind: kind)
        #expect(!item.isPreviewableViaDownload)
    }

    @Test("edge case: only RAW camera extensions report isRawImage, not regular images")
    func rawImageIsDistinctFromRegularImage() {
        let raw = FileItem(name: "photo.nef", path: "", dateModified: MockDate.date, size: 0, kind: TestKind.nef)
        let jpeg = FileItem(name: TestFile.photo, path: "", dateModified: MockDate.date, size: 0, kind: TestKind.photo)
        #expect(raw.isRawImage)
        #expect(!jpeg.isRawImage)
        #expect(jpeg.isImage)
        #expect(!raw.isImage)
    }

    @Test(
        "happy path: common archive kinds report isArchive",
        arguments: [
            TestKind.archive, TestKind.rar, TestKind.sevenZip, TestKind.tar, TestKind.gz, TestKind.bz2, TestKind.xz,
            TestKind.tgz, TestKind.archive.uppercased(),
        ]
    )
    func commonArchiveKindsAreArchives(kind: String) {
        let item = FileItem(name: "bundle.\(kind)", path: "", dateModified: MockDate.date, size: 0, kind: kind)
        #expect(item.isArchive)
    }

    @Test(
        "edge case: images, documents, media, and directories are not archives",
        arguments: [
            TestKind.photo, TestKind.pdf, TestKind.text, TestKind.video, FileItem.directoryKind,
        ]
    )
    func nonArchiveKindsAreNotArchives(kind: String) {
        let item = FileItem(name: "file", path: "", dateModified: MockDate.date, size: 0, kind: kind)
        #expect(!item.isArchive)
    }

    @Test(
        "happy path: media, images, PDFs, and ordinary text/code kinds are previewable",
        arguments: [
            TestKind.video, TestKind.mp3, TestKind.photo, TestKind.nef, TestKind.pdf, TestKind.text,
            TestKind.markdown, TestKind.json, TestKind.swift,
        ]
    )
    func previewableKinds(kind: String) {
        let item = FileItem(name: "file", path: "", dateModified: MockDate.date, size: 0, kind: kind)
        #expect(item.isPreviewable)
    }

    @Test(
        "edge case: archives and known binary formats are not previewable",
        arguments: [
            TestKind.archive, TestKind.exe, TestKind.dmg, TestKind.apk, TestKind.sqlite, TestKind.dll, TestKind.ttf,
            TestKind.psd,
        ]
    )
    func nonPreviewableKinds(kind: String) {
        let item = FileItem(name: "file", path: "", dateModified: MockDate.date, size: 0, kind: kind)
        #expect(!item.isPreviewable)
    }

    @Test(
        "happy path: mp4/mov/m4v video and mp3/wav/aac/m4a/flac audio are natively playable",
        arguments: [
            TestKind.video, TestKind.mov, TestKind.m4v, TestKind.video.uppercased(), TestKind.mp3, TestKind.wav,
            TestKind.aac, TestKind.m4a, TestKind.flac,
        ]
    )
    func nativelyPlayableStreamableKinds(kind: String) {
        let item = FileItem(name: "clip.\(kind)", path: "", dateModified: MockDate.date, size: 0, kind: kind)
        #expect(item.isNativelyPlayable)
    }

    @Test(
        "edge case: containers/codecs AVFoundation can't decode report isNativelyPlayable false",
        arguments: [
            TestKind.webm, TestKind.mkv, TestKind.avi, TestKind.wmv, TestKind.flv, TestKind.mpg, TestKind.mpeg,
            TestKind.ogg, TestKind.opus, TestKind.wma, TestKind.photo, FileItem.directoryKind,
        ]
    )
    func nonNativelyPlayableStreamableKinds(kind: String) {
        let item = FileItem(name: "clip.\(kind)", path: "", dateModified: MockDate.date, size: 0, kind: kind)
        #expect(!item.isNativelyPlayable)
    }

    @Test(
        "happy path: previewable kinds (native and VLC media, downloadable, plain text, browsable archives) are never flagged unsupported",
        arguments: [
            TestKind.video, TestKind.mp3, TestKind.mkv, TestKind.webm, TestKind.avi, TestKind.ogg, TestKind.wma,
            TestKind.photo, TestKind.nef, TestKind.pdf, TestKind.doc, TestKind.word, TestKind.text,
            TestKind.markdown, TestKind.archive, TestKind.rar,
        ]
    )
    func supportedKindsAreNotUnsupportedForPreview(kind: String) {
        let item = FileItem(name: "file.\(kind)", path: "", dateModified: MockDate.date, size: 0, kind: kind)
        #expect(!item.isUnsupportedForPreview)
    }

    @Test(
        "edge case: non-browsable archives and known binaries are unsupported",
        arguments: [
            TestKind.sevenZip, TestKind.tar, TestKind.gz, TestKind.exe, TestKind.dmg, TestKind.ttf,
            TestKind.epub,
        ]
    )
    func unsupportedKindsAreFlaggedUnsupportedForPreview(kind: String) {
        let item = FileItem(name: "file.\(kind)", path: "", dateModified: MockDate.date, size: 0, kind: kind)
        #expect(item.isUnsupportedForPreview)
    }

    @Test(
        "edge case: directories are never unsupported (they're not previewed at all, but the flag shouldn't claim they are)"
    )
    func directoryIsNotUnsupportedForPreview() {
        let item = FileItem(
            name: SampleName.documents,
            path: "",
            dateModified: MockDate.date,
            size: 0,
            kind: FileItem.directoryKind
        )
        #expect(!item.isUnsupportedForPreview)
    }

    @Test(
        "happy path: only zip and rar report isBrowsableArchive",
        arguments: [
            TestKind.archive, TestKind.rar, TestKind.archive.uppercased(), TestKind.rar.uppercased(),
        ]
    )
    func browsableArchiveKinds(kind: String) {
        let item = FileItem(name: "bundle.\(kind)", path: "", dateModified: MockDate.date, size: 0, kind: kind)
        #expect(item.isBrowsableArchive)
    }

    @Test(
        "edge case: other archive formats are not browsable client-side",
        arguments: [
            TestKind.sevenZip, TestKind.tar, TestKind.gz, TestKind.bz2, TestKind.xz, TestKind.tgz, TestKind.photo,
            FileItem.directoryKind,
        ]
    )
    func nonBrowsableArchiveKinds(kind: String) {
        let item = FileItem(name: "bundle.\(kind)", path: "", dateModified: MockDate.date, size: 0, kind: kind)
        #expect(!item.isBrowsableArchive)
    }

    @Test(
        "happy path: office and rich document kinds report isOfficeDocument and are previewable via download",
        arguments: [
            TestKind.doc, TestKind.word, TestKind.xls, TestKind.xlsx, TestKind.ppt, TestKind.pptx, TestKind.odt,
            TestKind.ods, TestKind.odp, TestKind.rtf, TestKind.word.uppercased(), TestKind.pptx.uppercased(),
            TestKind.rtf.uppercased(), TestKind.pages, TestKind.numbers,
        ]
    )
    func officeDocumentKinds(kind: String) {
        let item = FileItem(name: "report.\(kind)", path: "", dateModified: MockDate.date, size: 0, kind: kind)
        #expect(item.isOfficeDocument)
        #expect(item.isDownloadedRawForPreview)
        #expect(item.isPreviewableViaDownload)
    }

    @Test("A 3D model comes down raw for Quick Look and is never offered to the office editor")
    func modelIsPreviewedButNotAnOfficeDocument() {
        let kind = TestKind.usdz
        let item = FileItem(name: "chair.\(kind)", path: "", dateModified: MockDate.date, size: 0, kind: kind)
        #expect(item.isDownloadedRawForPreview)
        #expect(item.isPreviewableViaDownload)
        #expect(!item.isOfficeDocument)
    }

    @Test("Text, PDF, audio and office files sit on the page of the app, pictures and films on their own", arguments: [
        (TestKind.text, true), (TestKind.pdf, true), (TestKind.word, true), (TestKind.mp3, true), (
            TestKind.photo,
            false
        ), (TestKind.mov, false),
    ])
    func previewBackground(kind: String, isAppBackground: Bool) {
        let item = FileItem(name: "file", path: "", dateModified: MockDate.date, size: 0, kind: kind)
        #expect(item.isPreviewedOnAppBackground == isAppBackground)
    }

    @Test(
        "edge case: plain text and other kinds are not office documents",
        arguments: [
            TestKind.text, TestKind.pdf, TestKind.markdown, TestKind.csv, FileItem.directoryKind,
        ]
    )
    func nonOfficeDocumentKinds(kind: String) {
        let item = FileItem(name: "file", path: "", dateModified: MockDate.date, size: 0, kind: kind)
        #expect(!item.isOfficeDocument)
    }
}
