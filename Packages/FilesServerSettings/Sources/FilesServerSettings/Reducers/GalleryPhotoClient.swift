import ComposableArchitecture
import Foundation
import PhotosUI
import SwiftUI

struct GalleryPhotoClient: Sendable {
    var load: @Sendable (PhotosPickerItem) async -> Data?
}

extension GalleryPhotoClient: DependencyKey {
    static let liveValue = GalleryPhotoClient { try? await $0.loadTransferable(type: Data.self) }
    static let testValue = GalleryPhotoClient { _ in nil }
}

extension DependencyValues {
    var galleryPhoto: GalleryPhotoClient {
        get { self[GalleryPhotoClient.self] }
        set { self[GalleryPhotoClient.self] = newValue }
    }
}
