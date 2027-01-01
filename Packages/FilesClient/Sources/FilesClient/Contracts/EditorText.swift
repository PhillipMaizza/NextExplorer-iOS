public struct EditorText: Equatable, Sendable {
    public let content: String
    public let etag: String?

    public init(_ content: String, etag: String? = nil) {
        self.content = content
        self.etag = etag
    }
}
