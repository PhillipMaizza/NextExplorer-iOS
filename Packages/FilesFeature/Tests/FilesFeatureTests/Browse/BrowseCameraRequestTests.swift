import ComposableArchitecture
@testable import FilesFeature
import FilesSettings
import FilesSupport
import FilesSupportTestSupport
import Testing

@Suite(.isolatedDependencies)
@MainActor
struct BrowseCameraRequestTests {
    @Test(arguments: [true, false])
    func aCameraRequestResolvesPermissionIntoTheUploadPicker(isGranted: Bool) async {
        let store = BrowseFixtures.store { $0.cameraAccess = CameraAccessClient(resolve: { isGranted }) }

        await store.send(.presentedChanged(.upload(.cameraRequested)))
        await store.receive(\.presentedChanged) {
            $0.presented = .upload(isGranted ? .camera : .cameraDenied)
        }
    }

    @Test
    func theRequestKeepsWhateverWasPresentedUntilPermissionIsKnown() async {
        let store = BrowseFixtures.store { $0.cameraAccess = CameraAccessClient(resolve: { true }) }

        await store.send(.presentedChanged(.readOnlyInfo)) { $0.presented = .readOnlyInfo }
        await store.send(.presentedChanged(.upload(.cameraRequested)))
        await store.receive(\.presentedChanged) { $0.presented = .upload(.camera) }
    }
}
