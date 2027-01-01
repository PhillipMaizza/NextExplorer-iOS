import AuthClient
import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import Localization
import NetworkClient
@testable import ShareExtensionFeature
import ShareUploads
import Testing
import TestUtils

/// Opening the app, what each phase offers and accessibility announcements. Nested in `ShareUploadFeatureTests` so it
/// inherits `.serialized` with every other share upload suite.
extension ShareUploadFeatureTests {
    @MainActor
    @Suite(.isolatedDependencies)
    struct ShareUploadPresentationTests: ShareUploadHarness {
        @Test
        func openNextExplorerAsksTheSystemToOpenTheApp() async {
            let opened = LockIsolated(0)
            var state = ShareUploadFeature.State()
            state.phase = .signedOut
            let store = TestStore(initialState: state) {
                ShareUploadFeature()
            } withDependencies: {
                $0.openApp = OpenAppClient(isAvailable: true) { opened.withValue { $0 += 1 } }
            }
            await store.send(.openAppButtonTapped)
            await store.finish()
            #expect(opened.value == 1)
        }

        @Test(arguments: [true, false])
        func eachPhaseOffersItsOwnButtons(canOpenApp: Bool) {
            let expected: [ShareUploadFeature.Phase: (
                primary: ShareUploadFeature.Control?,
                secondary: ShareUploadFeature.Control?
            )] = [
                .loading: (nil, nil),
                .checking: (.upload, nil),
                .ready: (.upload, nil),
                .preparing: (.upload, nil),
                .handingOff: (.upload, nil),
                .partiallyPrepared: (.uploadReady, .retryFailed),
                .started: (nil, nil),
                .failed: (.retry, nil),
                .nothingToUpload: (nil, nil),
                .signedOut: (canOpenApp ? .openApp : nil, canOpenApp ? .retry : nil),
                .locked: (canOpenApp ? .openApp : nil, canOpenApp ? .retry : nil),
                .sessionUnreadable: (canOpenApp ? .openApp : nil, canOpenApp ? .retry : nil),
                .certificateRequired: (canOpenApp ? .openApp : nil, canOpenApp ? .retry : nil),
                .certificateRejected: (canOpenApp ? .openApp : nil, canOpenApp ? .retry : nil),
                .serverRefused(.changed): (canOpenApp ? .openApp : nil, canOpenApp ? .retry : nil),
            ]
            #expect(expected.count == ShareUploadFeature.Phase.previewCases.count, "every phase is covered")
            for (phase, buttons) in expected {
                var state = ShareUploadFeature.State()
                state.phase = phase
                state.canOpenApp = canOpenApp
                #expect(state.confirmControl == buttons.primary, "primary of \(phase)")
                #expect(state.retryControl == buttons.secondary, "secondary of \(phase)")
                #expect(
                    state.hasActions == (buttons.primary != nil || buttons.secondary != nil),
                    "footer of \(phase)"
                )
            }
        }

        @Test(arguments: [true, false])
        func openAppInstructionsShowOnlyWhereTheAppCannotBeOpened(canOpenApp: Bool) {
            for phase in ShareUploadFeature.Phase.previewCases {
                var state = ShareUploadFeature.State()
                state.phase = phase
                state.canOpenApp = canOpenApp
                let expected = !canOpenApp && (phase == .signedOut || phase == .locked)
                #expect(state.showsOpenAppInstructions == expected, "instructions of \(phase)")
            }
        }

        @Test
        func theUploadButtonWaitsForAFolderButRetryDoesNot() {
            var state = ShareUploadFeature.State()
            state.phase = .ready
            #expect(!state.isConfirmControlEnabled)
            state.credentials = .preview
            state.destination = SampleName.photos
            #expect(state.isConfirmControlEnabled)
            state.phase = .failed
            state.destination = ""
            #expect(state.isConfirmControlEnabled)
        }

        @Test(
            arguments: [
                (ShareUploadFeature.Phase.loading, false, false),
                (.signedOut, true, false),
                (.sessionUnreadable, false, false),
                (.ready, true, true),
                (.failed, true, true),
                (.started, true, true),
            ]
        )
        func theAccountAndFolderSectionsNeedCredentialsAndAPhaseThatShowsThem(
            phase: ShareUploadFeature.Phase,
            showsAccount: Bool,
            showsFolder: Bool
        ) {
            var state = ShareUploadFeature.State()
            state.phase = phase
            state.accounts = [.preview, .preview]
            #expect(!state.showsAccountSection)
            #expect(!state.showsFolderSection)
            state.credentials = .preview
            #expect(state.showsAccountSection == showsAccount)
            #expect(state.showsFolderSection == showsFolder)
        }

        @Test(
            arguments: [
                (ShareUploadFeature.Phase.preparing, true),
                (.handingOff, true),
                (.ready, false),
                (.started, false),
            ]
        )
        func preparationProgressShowsWhileItemsAreRead(phase: ShareUploadFeature.Phase, shows: Bool) {
            var state = ShareUploadFeature.State()
            state.phase = phase
            #expect(state.showsPreparationProgress == shows)
        }

        @Test(
            arguments: [
                (ShareUploadFeature.Phase.failed, true),
                (.partiallyPrepared, true),
                (.ready, false),
            ]
        )
        func theFailureListShowsOnlyWhereItemsFailed(phase: ShareUploadFeature.Phase, shows: Bool) {
            var state = ShareUploadFeature.State()
            state.phase = phase
            #expect(!state.showsFailureList)
            state.failures = [ItemFailure(index: 1, name: "x", cause: .other)]
            #expect(state.showsFailureList == shows)
        }

        @Test(
            arguments: [
                (ShareUploadFeature.Phase.ready, 1, true),
                (.checking, 1, true),
                (.ready, 0, false),
                (.preparing, 1, false),
            ]
        )
        func theLivePhotoNoteShowsBeforeTheUploadStarts(phase: ShareUploadFeature.Phase, photos: Int, shows: Bool) {
            var state = ShareUploadFeature.State()
            state.phase = phase
            state.livePhotoCount = photos
            #expect(state.showsLivePhotoNote == shows)
        }

        @Test
        func theNamesTitleFollowsTheItemCount() {
            var state = ShareUploadFeature.State()
            state.names = [EditableItemName(SharedItemName(base: SampleName.photos))]
            #expect(state.namesTitle == L10n.ShareUpload.nameLabel)
            state.names.append(EditableItemName(SharedItemName(base: SampleName.photos)))
            #expect(state.namesTitle == L10n.ShareUpload.namesLabel)
        }

        @Test
        func theAccountIsNamedWithItsUserAndServerThroughTheLocalizedFormat() {
            #expect(ShareUploadFeature.State.name(for: .preview) == L10n.ShareUpload.accountSummary(
                "phillip",
                TestHost.server
            ))
            var anonymous = SessionCredentials.preview
            anonymous.username = nil
            #expect(ShareUploadFeature.State.name(for: anonymous) == TestHost.server)
            anonymous.username = ""
            #expect(ShareUploadFeature.State.name(for: anonymous) == TestHost.server)
            anonymous.email = TestAccount.email
            #expect(ShareUploadFeature.State.name(for: anonymous) == L10n.ShareUpload.accountSummary(
                TestAccount.email,
                TestHost.server
            ))
        }

        @Test
        func retryDoesNothingWhereItMakesNoSense() async {
            for phase in [
                ShareUploadFeature.Phase.ready,
                .started,
                .nothingToUpload,
                .preparing,
                .handingOff,
                .checking,
                .loading,
            ] {
                var state = ShareUploadFeature.State()
                state.phase = phase
                let store = TestStore(initialState: state) { ShareUploadFeature() }
                await store.send(.retryButtonTapped)
            }
        }

        @Test
        func theResultIsAnnouncedAndTheSheetClosesAfterTheShortDelay() async {
            let announcements = LockIsolated<[String]>([])
            let clock = TestClock()
            let store = store(
                defaults: UploadDefaults(folderPath: SampleName.photos),
                clock: clock,
                announcements: announcements
            )
            await becomeReady(store, folder: SampleName.photos)
            await uploadCleanly(store)

            #expect(announcements.value == [L10n.ShareUpload.started])
            await clock.advance(by: .seconds(1.5))
            await store.receive(.delegate(.close(completed: true)))
        }

        @Test
        func filesKeptForTheAppAreAnnouncedWithAnAskToOpenIt() async {
            let announcements = LockIsolated<[String]>([])
            let store = store(
                defaults: UploadDefaults(folderPath: SampleName.photos),
                clock: ImmediateClock(),
                deferredCount: 2,
                announcements: announcements
            )
            await becomeReady(store, folder: SampleName.photos)
            await uploadCleanly(store, deferred: 2)

            #expect(announcements.value == [L10n.ShareUpload.startedDeferred])
            #expect(store.state.startedMessage == L10n.ShareUpload.startedDeferred)
            await store.receive(.delegate(.close(completed: true)))
        }

        @Test
        func withVoiceOverTheSheetStaysOpenLongerThanTheShortDelay() async {
            let announcements = LockIsolated<[String]>([])
            let clock = TestClock()
            let store = store(
                defaults: UploadDefaults(folderPath: SampleName.photos),
                clock: clock,
                isAssistive: true,
                announcements: announcements
            )
            await becomeReady(store, folder: SampleName.photos)
            await uploadCleanly(store)

            await clock.advance(by: .seconds(2))
            #expect(store.state.phase == .started, "still open after the short delay")
            await clock.advance(by: .seconds(6))
            await store.receive(.delegate(.close(completed: true)))
            #expect(announcements.value == [L10n.ShareUpload.started])
        }
    }
}
