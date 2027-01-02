import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import ReducerLaws
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct VersionLawTests {
    private nonisolated static let item = BrowseFixtures.file(TestFile.aText, in: TestFolder.docs)
    private nonisolated static let version = FileVersion(
        id: "v1", size: 1, modifiedAt: MockDate.date, capturedAt: MockDate.date
    )
    private nonisolated static let history = FileVersionHistory(
        isEnabled: true,
        versions: [version],
        totalBytes: 1,
        rights: .init(canSee: true, canDownload: true, canRestore: true, canRemove: true)
    )

    private nonisolated static func versions(_ dialog: VersionsDialog? = nil) -> VersionsFeature.State {
        var state = VersionsFeature.State()
        state.serverURL = TestHost.serverURL
        state.account = TestUser.jdoe
        state.item = item
        state.histories = [item.id: history]
        state.dialog = dialog
        return state
    }

    private nonisolated static func change(
        _ path: [VersionsFeature.Action],
        call: @escaping @Sendable (inout FilesClient, HeldCall) -> Void
    ) -> ChangeLaw<VersionsFeature> {
        ChangeLaw<VersionsFeature>(\.changeFailed, state: versions(), path: path) { values, held in
            values.filesClient.fetchVersions = { _, _ in history }
            call(&values.filesClient, held)
        }
    }

    @Test(arguments: [
        change([.restoreButtonTapped(version), .restoreConfirmed(version)]) { client, held in
            client.restoreVersion = { _, _, _ in try await held() }
        },
        change([.renameButtonTapped(version), .renameConfirmed(version, label: TestValue.other)], call: holdUpdate),
        change([.pinToggled(version)], call: holdUpdate),
        change([.deleteButtonTapped(version), .deleteConfirmed(version)], call: holdDelete),
        change([.deleteAllButtonTapped, .deleteAllConfirmed], call: holdDelete),
        change([.saveCopyButtonTapped(version)]) { client, held in
            client.copyVersion = { _, _, _, _ in
                try await held()
                return TestPath.docsNew
            }
        },
    ])
    func changing(_ law: ChangeLaw<VersionsFeature>) async {
        await law.check(VersionsFeature(), failure: LawError.refused)
    }

    @Sendable
    private nonisolated static func holdUpdate(_ client: inout FilesClient, _ held: HeldCall) {
        client.updateVersion = { _, _, _, _, _ in
            try await held()
            return version
        }
    }

    @Sendable
    private nonisolated static func holdDelete(_ client: inout FilesClient, _ held: HeldCall) {
        client.deleteVersions = { _, _, _ in try await held() }
    }

    @Test(arguments: [
        ReloadLaw<VersionsFeature>(
            \.textFailed, state: versions(), load: .viewTextButtonTapped(version)
        ) { values, held in
            values.filesClient.versionText = { _, _, _ in
                try await held()
                throw LawError.refused
            }
        },
    ])
    func readingText(_ law: ReloadLaw<VersionsFeature>) async {
        await law.check(VersionsFeature(), failure: LawError.refused)
    }
}
