import AVFoundation
import ComposableArchitecture

struct CameraAccessClient: Sendable {
    var resolve: @Sendable () async -> Bool

    func resolvedUploadPicker() async -> UploadReviewFeature.Picker {
        await resolve() ? .camera : .cameraDenied
    }
}

extension CameraAccessClient: DependencyKey {
    static let liveValue = CameraAccessClient(resolve: { @MainActor in
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            true
        case .notDetermined:
            await AVCaptureDevice.requestAccess(for: .video)
        default:
            false
        }
    })

    static let testValue = CameraAccessClient(resolve: { false })
}

extension DependencyValues {
    var cameraAccess: CameraAccessClient {
        get { self[CameraAccessClient.self] }
        set { self[CameraAccessClient.self] = newValue }
    }
}
