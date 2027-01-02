import CoreModels
import Foundation
import Localization
@testable import ShareExtensionFeature
import Testing
import TestUtils

struct ShareUploadDisplayTests {
    private enum Constants {
        static let itemCount = 3
        static let stagedCount = 2
        static let preparingTotal = 5
    }

    private func makeState(phase: ShareUploadFeature.Phase, destination: String = "") -> ShareUploadFeature.State {
        var state = ShareUploadFeature.State()
        state.phase = phase
        state.destination = destination
        state.itemCount = Constants.itemCount
        state.stagedCount = Constants.stagedCount
        state.preparingTotal = Constants.preparingTotal
        return state
    }

    @Test(
        "Each phase says what the line under the title should say",
        arguments: [
            (ShareUploadFeature.Phase.loading, false),
            (.checking, true),
            (.signedOut, false),
            (.locked, false),
            (.sessionUnreadable, false),
            (.nothingToUpload, false),
            (.ready, true),
            (.preparing, true),
            (.handingOff, true),
            (.partiallyPrepared, true),
            (.started, false),
            (.failed, false),
            (.certificateRequired, false),
            (.certificateRejected, false),
            (.serverRefused(.changed), false),
        ]
    )
    func subtitleExistsOnlyWhereThereIsSomethingToSay(_ phase: ShareUploadFeature.Phase, _ hasSubtitle: Bool) {
        #expect((makeState(phase: phase).subtitle != nil) == hasSubtitle)
    }

    @Test("A folder shows by its path, and an empty one invites choosing", arguments: [
        ("", L10n.ShareUpload.folderChoose, L10n.ShareUpload.folderChoose),
        (SampleName.photos, SampleName.photos, L10n.Common.change),
    ])
    func destinationPresentation(destination: String, label: String, button: String) {
        let state = makeState(phase: .ready, destination: destination)
        #expect(state.destinationLabel == label)
        #expect(state.folderButtonTitle == button)
    }

    #if os(macOS)
        @Test(
            "A phase that blocks the upload shows a problem notice, and a started upload shows a done notice",
            arguments: [
                (ShareUploadFeature.Phase.loading, false),
                (.checking, false),
                (.signedOut, true),
                (.locked, true),
                (.sessionUnreadable, true),
                (.nothingToUpload, true),
                (.ready, false),
                (.preparing, false),
                (.handingOff, false),
                (.partiallyPrepared, false),
                (.started, true),
                (.failed, true),
                (.certificateRequired, true),
                (.certificateRejected, true),
                (.serverRefused(.changed), true),
            ]
        )
        func noticeAppearsOnlyForOutcomes(_ phase: ShareUploadFeature.Phase, _ hasNotice: Bool) {
            #expect((makeState(phase: phase).macNotice != nil) == hasNotice)
        }

        @Test("A ready sheet shows the notice only after the default folder went missing")
        func defaultFolderNotice() {
            var state = makeState(phase: .ready)
            #expect(state.macNotice == nil)
            state.entry = .defaultFolderUnavailable
            #expect(state.macNotice == .problem(L10n.ShareUpload.defaultFolderUnavailable))
        }

        @Test("A ready sheet says when the server did not answer")
        func unreachableNotice() {
            var state = makeState(phase: .ready)
            state.connection = .unreachable
            #expect(state.macNotice == .problem(L10n.ShareUpload.unreachable(state.serverName)))
        }
    #endif
}

extension ShareUploadDisplayTests {
    @Test("Only the phases that are busy preparing or handing off are working", arguments: [
        (ShareUploadFeature.Phase.loading, false),
        (.checking, true),
        (.signedOut, false),
        (.locked, false),
        (.sessionUnreadable, false),
        (.nothingToUpload, false),
        (.ready, false),
        (.preparing, true),
        (.handingOff, true),
        (.partiallyPrepared, false),
        (.started, false),
        (.failed, false),
        (.certificateRequired, false),
        (.certificateRejected, false),
        (.serverRefused(.changed), false),
    ])
    func workingPhases(phase: ShareUploadFeature.Phase, isWorking: Bool) {
        #expect(phase.isWorking == isWorking)
    }

    @Test("The cancel button says Close once the uploads started, and Cancel before that", arguments: [
        (ShareUploadFeature.Phase.started, L10n.Common.close),
        (.ready, L10n.Common.cancel),
        (.preparing, L10n.Common.cancel),
        (.failed, L10n.Common.cancel),
    ])
    func cancelTitleFollowsThePhase(phase: ShareUploadFeature.Phase, title: String) {
        #expect(phase.cancelTitle == title)
    }
}
