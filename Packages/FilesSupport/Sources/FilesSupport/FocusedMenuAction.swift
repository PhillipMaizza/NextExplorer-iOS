#if os(macOS)
    import SwiftUI

    public struct FocusedMenuAction {
        let perform: () -> Void

        public init(perform: @escaping () -> Void) {
            self.perform = perform
        }

        public func callAsFunction() {
            perform()
        }
    }

    public extension FocusedValues {
        @Entry var archiveFolderBack: FocusedMenuAction?
        @Entry var printPreview: FocusedMenuAction?
        @Entry var previewZoom: PreviewZoomActions?
    }

    public enum MacZoomStep {
        case zoomIn, zoomOut, fit
    }

    /// ⌘+, ⌘− and ⌘0 for the image preview on screen, published by `MacPreviewZoom`.
    public struct PreviewZoomActions {
        let perform: (MacZoomStep) -> Void

        public init(perform: @escaping (MacZoomStep) -> Void) {
            self.perform = perform
        }

        public func zoomIn() {
            perform(.zoomIn)
        }

        public func zoomOut() {
            perform(.zoomOut)
        }

        public func zoomToFit() {
            perform(.fit)
        }
    }
#endif
