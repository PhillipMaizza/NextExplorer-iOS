#if os(iOS)
    import SwiftUI

    public struct PadItemActions {
        public let getInfo: () -> Void
        public let open: (() -> Void)?
        public let rename: (() -> Void)?
        public let duplicate: (() -> Void)?
        public let copyPath: (() -> Void)?
    }

    public extension FocusedValues {
        @Entry var padItemActions: PadItemActions?
    }
#endif
