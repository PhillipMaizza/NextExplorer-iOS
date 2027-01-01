import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesShareLinks
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct EditShareInlineTests {
    private let serverURL = TestHost.serverURL

    private func state(_ presentation: EditShareFeature.Presentation) -> EditShareFeature.State {
        EditShareFeature.State(
            serverURL: serverURL, share: .editFixture(), now: MockDate.date, presentation: presentation
        )
    }

    private func store(
        _ initial: EditShareFeature.State
    ) -> TestStoreOf<EditShareFeature> {
        TestStore(initialState: initial) { EditShareFeature() } withDependencies: {
            $0.date = .constant(MockDate.date)
        }
    }

    @Test
    func aPasswordlessInlineSaveThatAsksForAPasswordReportsItAsFailed() async {
        var initial = state(.popover(.inline))
        initial.isPasswordEnabled = true
        let store = store(initial)

        await store.send(.saveButtonTapped) { $0.fieldError = .passwordRequired }
        await store.receive(.delegate(.saveFailed(L10n.CreateShare.errorPasswordRequired)))
    }

    @Test
    func anInlineSaveWithAPastExpiryReportsItAsFailed() async {
        var initial = state(.popover(.inline))
        initial.accessChoice = .canEdit
        initial.expiryPreset = .custom
        initial.expiresAt = MockDate.date
        let store = store(initial)

        await store.send(.saveButtonTapped) { $0.fieldError = .pastExpiration }
        await store.receive(.delegate(.saveFailed(L10n.CreateShare.errorPastExpiration)))
    }

    @Test("The limit popover opens on specific users; every other presentation keeps the share target", arguments: [
        (EditShareFeature.Presentation.popover(.limit), ShareTarget.users),
        (.sheet, .anyone),
        (.popover(.expiry), .anyone),
        (.popover(.renew), .anyone),
        (.popover(.password), .anyone),
        (.popover(.label), .anyone),
        (.popover(.inline), .anyone),
    ])
    func thePresentationDecidesTheShareTarget(presentation: EditShareFeature.Presentation, target: ShareTarget) {
        #expect(state(presentation).target == target)
    }

    @Test
    func anInlineAccessChoiceAppliesItsPermissionsFromTheShareChoice() {
        let share = Share.editFixture()
        let inline = EditShareFeature.State(
            serverURL: serverURL,
            share: share,
            now: MockDate.date,
            inline: .access(.canEdit)
        )
        var expected = state(.popover(.inline))
        expected.permissions = ShareAccessChoice.canEdit.applied(to: expected.permissions, from: expected.accessChoice)
        expected.accessChoice = .canEdit

        #expect(inline == expected)
    }

    @Test
    func anInlinePermissionSwitchSelectsCustomWithThosePermissions() {
        var permissions = Share.editFixture().permissions.effective(for: .readonly)
        permissions.canUpload.toggle()
        let inline = EditShareFeature.State(
            serverURL: serverURL, share: .editFixture(), now: MockDate.date, inline: .permissions(permissions)
        )

        #expect(inline.accessChoice == .custom)
        #expect(inline.permissions == permissions)
        #expect(inline.presentation == .popover(.inline))
    }

    @Test
    func endingARenameWithAChangeSavesIt() async {
        let name = TestID.name()
        let updated = Share.editFixture(label: name)
        var initial = state(.popover(.label))
        initial.label = name
        initial.$shareLinksRevision.withLock { $0 = 0 }
        let gate = AsyncGate()
        let store = TestStore(initialState: initial) { EditShareFeature() } withDependencies: {
            $0.date = .constant(MockDate.date)
            $0.filesClient.updateShareLink = { _, _, _ in
                try await gate.wait()
                return updated
            }
        }

        await store.send(.labelEditEnded)
        await store.receive(\.saveButtonTapped) { $0.stage = .saving }
        gate.open()
        await store.receive(\.saveResponse.success) {
            $0.stage = .editing
            $0.$shareLinksRevision.withLock { $0 = 1 }
        }
        await store.receive(.delegate(.updated(updated)))
    }

    @Test("Ending a rename without a change or with a blank name asks to dismiss", arguments: [
        nil, "", TestValue.blank,
    ])
    func endingARenameWithNothingToSaveAsksToDismiss(typed: String?) async {
        var initial = state(.popover(.label))
        initial.label = typed ?? initial.label
        let store = store(initial)

        await store.send(.labelEditEnded)
        await store.receive(.delegate(.dismissed))
    }

    @Test("Ending a rename outside the label popover does nothing", arguments: [
        EditShareFeature.Presentation.sheet, .popover(.inline), .popover(.expiry), .popover(.renew),
        .popover(.password), .popover(.limit),
    ])
    func endingARenameOutsideTheLabelPopoverDoesNothing(presentation: EditShareFeature.Presentation) async {
        await store(state(presentation)).send(.labelEditEnded)
    }

    @Test
    func aFailedSaveReportsItsMessageToTheParent() async {
        let failure = FilesClientError.server(statusCode: 403)
        var initial = state(.popover(.inline))
        initial.label = TestID.name()
        let store = TestStore(initialState: initial) { EditShareFeature() } withDependencies: {
            $0.date = .constant(MockDate.date)
            $0.filesClient.updateShareLink = { _, _, _ in throw failure }
        }

        await store.send(.saveButtonTapped) { $0.stage = .saving }
        await store.receive(\.saveResponse.failure) {
            $0.stage = .editing
            $0.errorMessage = failure.userMessage
        }
        await store.receive(.delegate(.saveFailed(failure.userMessage)))
    }
}
