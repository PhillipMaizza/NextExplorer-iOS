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
    @Entry var toggleSidebar: FocusedMenuAction?
}

public enum PreviewZoomStep {
    case zoomIn, zoomOut, fit
}

/// ⌘+, ⌘− and ⌘0 for the image preview on screen, published by `PreviewZoomKeys`.
public struct PreviewZoomActions {
    let perform: (PreviewZoomStep) -> Void

    public init(perform: @escaping (PreviewZoomStep) -> Void) {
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
