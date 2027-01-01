import AVFoundation
import ComposableArchitecture

public struct CameraAccessClient: Sendable {
    public var resolve: @Sendable () async -> Bool

    public init(resolve: @escaping @Sendable () async -> Bool) {
        self.resolve = resolve
    }

    public func resolvedUploadPicker() async -> UploadReviewFeature.Picker {
        await resolve() ? .camera : .cameraDenied
    }
}

extension CameraAccessClient: DependencyKey {
    public static let liveValue = CameraAccessClient(resolve: { @MainActor in
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            true
        case .notDetermined:
            await AVCaptureDevice.requestAccess(for: .video)
        default:
            false
        }
    })

    public static let testValue = CameraAccessClient(resolve: { false })
}

public extension DependencyValues {
    var cameraAccess: CameraAccessClient {
        get { self[CameraAccessClient.self] }
        set { self[CameraAccessClient.self] = newValue }
    }
}
