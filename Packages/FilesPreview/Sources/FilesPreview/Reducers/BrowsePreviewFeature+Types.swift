public extension BrowsePreviewFeature.State {
    struct PreviewTraits: OptionSet, Equatable, Sendable {
        public let rawValue: Int

        public init(rawValue: Int) {
            self.rawValue = rawValue
        }

        /// The open file came from a search hit, not this folder's listing: it can live in another
        /// folder or be hidden here, so its gallery holds it alone.
        public static let outsideListing = Self(rawValue: 1 << 0)
        /// The gallery handed a text file to the editor (its Edit button): the cover shows the editor
        /// for `previewItem` until it closes back to the gallery.
        public static let editing = Self(rawValue: 1 << 1)
    }

    struct TextSaveConflict: Equatable, Sendable {
        public enum Phase: Equatable, Sendable {
            case asking
            case dismissed
        }

        public let pendingText: String
        public var phase = Phase.asking

        public init(pendingText: String) {
            self.pendingText = pendingText
        }
    }
}
