import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesServerSettings
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

extension AccessRulesFeatureTests {
    @Test("Saving keeps what another admin added, changed or removed since the page loaded")
    func aSaveKeepsAnotherAdminsChanges() async {
        let mine = rule("1", TestFolder.docs)
        var edited = mine
        edited.permission = .hidden
        let removedByOther = rule("2", TestFolder.reports)
        let addedByOther = rule("3", TestFolder.capitalOther, .hidden)
        let sent = LockIsolated<[AccessRule]>([])
        let store = makeStore(
            loadedState([mine, removedByOther], drafts: [edited, removedByOther]),
            fetch: { SystemSettings(thumbnails: ThumbnailSettings(), accessRules: [mine, addedByOther]) },
            update: { rules in
                sent.setValue(rules)
                return rules
            }
        )

        await store.send(.onAppear)
        await store.receive(\.settingsResponse.success)
        await store.send(.saveButtonTapped) { $0.phase = .saving }
        await store.receive(\.saveResponse.success) {
            $0.phase = .loaded
            $0.loaded = [edited, addedByOther]
            $0.drafts = [edited, addedByOther]
        }
        await store.receive(.delegate(.saved))
        #expect(sent.value == [edited, addedByOther])
    }

    @Test("A rule another admin tightened keeps its place, because the server follows the first one that matches")
    func aSaveKeepsTheOrderOfTheRules() async {
        let loaded = rule("1", TestFolder.docs)
        let tightened = rule("1", TestFolder.docs, .hidden)
        let broader = rule("2", TestFolder.reports)
        let mine = rule("3", TestFolder.capitalOther)
        let store = makeStore(
            loadedState([loaded, broader], drafts: [loaded, broader, mine]),
            fetch: { SystemSettings(thumbnails: ThumbnailSettings(), accessRules: [tightened, broader]) },
            update: { $0 }
        )

        await store.send(.saveButtonTapped) { $0.phase = .saving }
        await store.receive(\.saveResponse.success) {
            $0.phase = .loaded
            $0.loaded = [tightened, broader, mine]
            $0.drafts = [tightened, broader, mine]
        }
        await store.receive(.delegate(.saved))
    }

    @Test("Two new rules for one folder are both kept, in place of the one another admin added")
    func twoNewRulesForOneFolderAreBothKept() async {
        let theirs = rule("1", TestFolder.docs, .hidden)
        let first = rule("2", TestFolder.docs)
        let second = rule("3", TestFolder.docs, .hidden)
        let store = makeStore(
            loadedState([], drafts: [first, second]),
            fetch: { SystemSettings(thumbnails: ThumbnailSettings(), accessRules: [theirs]) },
            update: { $0 }
        )

        await store.send(.saveButtonTapped) { $0.phase = .saving }
        await store.receive(\.saveResponse.success) {
            $0.phase = .loaded
            $0.loaded = [first, second]
            $0.drafts = [first, second]
        }
        await store.receive(.delegate(.saved))
    }
}
