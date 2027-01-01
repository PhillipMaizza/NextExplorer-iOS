import FilesSupport
import SwiftUI

@MainActor
final class PreviewZoomController {
    private var handler: ((PreviewZoomStep) -> Void)?

    func attach(_ handler: @escaping (PreviewZoomStep) -> Void) {
        self.handler = handler
    }

    func zoom(_ step: PreviewZoomStep) {
        handler?(step)
    }
}

extension EnvironmentValues {
    @Entry var previewZoomController: PreviewZoomController?
}

struct PreviewZoomKeys: ViewModifier {
    var isEnabled = true
    @State private var controller = PreviewZoomController()

    func body(content: Content) -> some View {
        content
            .environment(\.previewZoomController, isEnabled ? controller : nil)
            .focusedSceneValue(\.previewZoom, isEnabled ? PreviewZoomActions { controller.zoom($0) } : nil)
        #if os(macOS)
            .accessibilityZoomAction { action in
                controller.zoom(action.direction == .zoomIn ? .zoomIn : .zoomOut)
            }
        #endif
    }
}
