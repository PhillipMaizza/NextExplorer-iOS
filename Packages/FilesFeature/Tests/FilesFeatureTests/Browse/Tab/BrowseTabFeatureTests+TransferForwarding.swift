import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

extension BrowseTabFeatureTests {
    private var report: FileItem {
        BrowseFixtures.file(SampleName.reportPDF, in: TestFolder.docs)
    }

    @Test("The root folder passes its download, pin and unpin requests up to the tab")
    func theRootForwardsTransferRequests() async {
        let store = makeStore()

        await store.send(.root(.delegate(.tab(.downloadRequested([report])))))
        await store.receive(.delegate(.tab(.downloadRequested([report]))))
        await store.send(.root(.delegate(.tab(.offlinePinRequested([report])))))
        await store.receive(.delegate(.tab(.offlinePinRequested([report]))))
        await store.send(.root(.delegate(.tab(.offlineUnpinRequested(path: report.id)))))
        await store.receive(.delegate(.tab(.offlineUnpinRequested(path: report.id))))
    }

    @Test("A pushed folder passes its download, pin and unpin requests up to the tab")
    func aPushedFolderForwardsTransferRequests() async {
        let state = makeState(pushing: ["A"])
        let id = state.path.ids[0]
        let store = makeStore(state)

        await store.send(.path(.element(id: id, action: .delegate(.tab(.downloadRequested([report]))))))
        await store.receive(.delegate(.tab(.downloadRequested([report]))))
        await store.send(.path(.element(id: id, action: .delegate(.tab(.offlinePinRequested([report]))))))
        await store.receive(.delegate(.tab(.offlinePinRequested([report]))))
        await store.send(.path(.element(id: id, action: .delegate(.tab(.offlineUnpinRequested(path: report.id))))))
        await store.receive(.delegate(.tab(.offlineUnpinRequested(path: report.id))))
    }
}
