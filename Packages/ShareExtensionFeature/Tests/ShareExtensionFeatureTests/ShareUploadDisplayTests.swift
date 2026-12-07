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
        ]
    )
    func subtitleExistsOnlyWhereThereIsSomethingToSay(_ phase: ShareUploadFeature.Phase, _ hasSubtitle: Bool) {
        #expect((makeState(phase: phase).subtitle != nil) == hasSubtitle)
    }

    @Test("The subtitle counts files when ready and steps while preparing")
    func subtitleText() {
        let ready = makeState(phase: .ready)
        #expect(ready.subtitle == L10n.ShareUpload.itemCount(Constants.itemCount))
        let preparing = makeState(phase: .preparing)
        #expect(preparing.subtitle == L10n.ShareUpload.preparing(preparing.preparingStep, Constants.preparingTotal))
        let partial = makeState(phase: .partiallyPrepared)
        #expect(partial.subtitle == L10n.ShareUpload.readyCount(Constants.stagedCount))
    }

    @Test("A folder shows by its path, and an empty one invites choosing", arguments: ["", SampleName.photos])
    func destinationPresentation(_ destination: String) {
        let state = makeState(phase: .ready, destination: destination)
        let isEmpty = destination.isEmpty
        #expect(state.destinationLabel == (isEmpty ? L10n.ShareUpload.folderChoose : destination))
        #expect(state.folderButtonTitle == (isEmpty ? L10n.ShareUpload.folderChoose : L10n.Common.change))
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
            ]
        )
        func noticeAppearsOnlyForOutcomes(_ phase: ShareUploadFeature.Phase, _ hasNotice: Bool) {
            #expect((makeState(phase: phase).macNotice != nil) == hasNotice)
        }

        @Test("A ready sheet shows the notice only after the default folder went missing")
        func defaultFolderNotice() {
            var state = makeState(phase: .ready)
            #expect(state.macNotice == nil)
            state.notice = .defaultFolderUnavailable
            #expect(state.macNotice == .problem(L10n.ShareUpload.defaultFolderUnavailable))
        }
    #endif
}
