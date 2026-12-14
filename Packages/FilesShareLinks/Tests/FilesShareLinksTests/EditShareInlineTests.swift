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

    @Test
    func theLimitPopoverOpensOnSpecificUsersAndEveryOtherPresentationKeepsTheShareTarget() {
        #expect(state(.popover(.limit)).target == .users)
        for presentation in [
            EditShareFeature.Presentation.sheet, .popover(.expiry), .popover(.renew),
            .popover(.password), .popover(.label), .popover(.inline),
        ] {
            #expect(state(presentation).target == .anyone)
        }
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

    @Test
    func endingARenameWithoutAChangeOrWithABlankNameAsksToDismiss() async {
        let unchanged = store(state(.popover(.label)))
        await unchanged.send(.labelEditEnded)
        await unchanged.receive(.delegate(.dismissed))

        var blank = state(.popover(.label))
        blank.label = "   "
        let blanked = store(blank)
        await blanked.send(.labelEditEnded)
        await blanked.receive(.delegate(.dismissed))
    }

    @Test
    func endingARenameOutsideTheLabelPopoverDoesNothing() async {
        for presentation in [EditShareFeature.Presentation.sheet, .popover(.inline)] {
            await store(state(presentation)).send(.labelEditEnded)
        }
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
