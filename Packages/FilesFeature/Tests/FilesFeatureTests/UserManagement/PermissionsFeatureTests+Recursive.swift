import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import FilesPermissions
import Testing
import TestUtils

extension PermissionsFeatureTests {
    @Test("The recursive switch on a folder is kept as set, on and off")
    func theRecursiveSwitchIsStored() async {
        let folder = permissions(path: TestFolder.projects, mode: 0o40_755, isDirectory: true)
        let store = makeStore(loadedState(
            folder,
            item: file(TestFolder.projects, path: "", kind: FileItem.directoryKind)
        ))

        await store.send(.recursiveChanged(true)) { $0.recursive = true }
        await store.send(.recursiveChanged(false)) { $0.recursive = false }
    }
}
