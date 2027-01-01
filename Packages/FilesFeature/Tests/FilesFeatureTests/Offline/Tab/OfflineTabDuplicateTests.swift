import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import FilesSettings
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct OfflineTabDuplicateTests {
    @Test("A listing that repeats a path keeps its first row instead of trapping")
    func repeatedPathsKeepTheFirstRow() async {
        let first = LocalDownload(
            url: URL(fileURLWithPath: "/tmp/\(SampleName.reportPDF)"),
            fileName: SampleName.reportPDF,
            size: 1,
            modifiedDate: .distantPast
        )
        let second = LocalDownload(url: first.url, fileName: first.fileName, size: 2, modifiedDate: .distantFuture)
        let store = TestStore(initialState: OfflineTabFeature.State(serverURL: nil)) { OfflineTabFeature() }

        await store.send(.downloadsResponse(.success([first, second]))) {
            $0.phase = .loaded
            $0.downloads = [first]
        }
        await store.receive(.delegate(.listed))
    }
}
