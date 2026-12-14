import Foundation

public struct KeptFilesShare: Equatable, Identifiable, Sendable {
    public let urls: [URL]

    public init(urls: [URL]) {
        self.urls = urls
    }

    public var id: [URL] {
        urls
    }
}
