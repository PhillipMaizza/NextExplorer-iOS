import FilesSupport

public extension CameraAccessClient {
    func resolvedUploadPicker() async -> UploadReviewFeature.Picker {
        await resolve() ? .camera : .cameraDenied
    }
}
