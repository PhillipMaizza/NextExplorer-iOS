#if os(iOS)
    import FilesSettings
    import SwiftUI
    import UIKit
    import UniformTypeIdentifiers

    #if os(macOS)
    #endif

    /// Thin `UIImagePickerController` wrapper pinned to the camera; SwiftUI has no native camera
    /// capture. Offers both capture modes so the system camera shows its Photo/Video switch;
    /// `allowsEditing` gives the built in trim/crop step after the shot. Hands back a file written
    /// into `UploadStagingLocation` (a JPEG for a photo, the recorded movie for a video), or nil
    /// if the user cancels.
    struct CameraPicker: UIViewControllerRepresentable {
        let onCapture: (URL?) -> Void

        func makeUIViewController(context: Context) -> UIImagePickerController {
            let controller = UIImagePickerController()
            controller.sourceType = .camera
            controller.mediaTypes = [UTType.image.identifier, UTType.movie.identifier]
            controller.videoQuality = .typeHigh
            controller.allowsEditing = true
            controller.delegate = context.coordinator
            return controller
        }

        func updateUIViewController(_: UIImagePickerController, context _: Context) {}

        func makeCoordinator() -> Coordinator {
            Coordinator(onCapture: onCapture)
        }

        final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
            private let onCapture: (URL?) -> Void
            /// The photo is encoded off the main thread while the camera stays on screen, so a second
            /// tap on Use Photo must not stage and upload it again.
            private var isSavingPhoto = false

            init(onCapture: @escaping (URL?) -> Void) {
                self.onCapture = onCapture
            }

            func imagePickerController(
                _: UIImagePickerController,
                didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
            ) {
                if let movieURL = info[.mediaURL] as? URL {
                    onCapture(UploadStagingLocation.stageRecording(movieURL, at: Date()))
                    return
                }
                let image = info[.editedImage] as? UIImage ?? info[.originalImage] as? UIImage
                guard let image else {
                    onCapture(nil)
                    return
                }
                guard !isSavingPhoto else { return }
                isSavingPhoto = true
                let onCapture = onCapture
                Task {
                    let staged = await Task.detached(priority: .userInitiated) {
                        image.jpegData(compressionQuality: 0.9)
                            .flatMap { UploadStagingLocation.stagePhoto($0, at: Date()) }
                    }.value
                    onCapture(staged)
                }
            }

            func imagePickerControllerDidCancel(_: UIImagePickerController) {
                onCapture(nil)
            }
        }
    }
#endif
