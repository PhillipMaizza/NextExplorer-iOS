import DesignSystem
import SwiftUI

enum ThumbState {
    case loading
    case image(PlatformImage)
    case snippet(String)
    case empty
    init(image: PlatformImage?, isFinal: Bool) {
        self = image.map(Self.image) ?? (isFinal ? .empty : .loading)
    }

    init(snippet: String?, isFinal: Bool) {
        self = snippet.map(Self.snippet) ?? (isFinal ? .empty : .loading)
    }

    var image: PlatformImage? {
        if case let .image(image) = self {
            image
        } else {
            nil
        }
    }

    var snippet: String? {
        if case let .snippet(text) = self {
            text
        } else {
            nil
        }
    }

    var isEmpty: Bool {
        if case .empty = self {
            true
        } else {
            false
        }
    }
}
