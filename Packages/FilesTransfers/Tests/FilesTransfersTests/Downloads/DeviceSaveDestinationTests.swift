import CoreModels
@testable import FilesTransfers
import Testing
import TestUtils

struct DeviceSaveDestinationTests {
    @Test(arguments: [
        TestKind.photo, TestKind.photo.uppercased(), TestKind.jpeg, TestKind.png, TestKind.heic, TestKind.heif,
        TestKind.gif, TestKind.tif, TestKind.tiff, TestKind.dng,
    ])
    func pictureKindsGoToPhotos(kind: String) {
        #expect(DeviceSaveDestination.destination(forKind: kind) == .photos(isVideo: false))
    }

    @Test(arguments: [TestKind.mov, TestKind.video.uppercased(), TestKind.m4v])
    func videoKindsGoToPhotosAsVideos(kind: String) {
        #expect(DeviceSaveDestination.destination(forKind: kind) == .photos(isVideo: true))
    }

    @Test(arguments: [
        TestKind.pdf, TestKind.text, TestKind.archive, TestKind.svg, TestKind.psd, TestKind.webp, TestKind.mkv, "",
        FileItem.directoryKind,
    ])
    func everythingElseGoesThroughSaveToFiles(kind: String) {
        #expect(DeviceSaveDestination.destination(forKind: kind) == .files)
    }
}
