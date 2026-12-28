@testable import DesignSystem
import Foundation
import Testing
import TestUtils

@MainActor
@Suite("DSToastPresenter")
struct DSToastPresenterTests {
    @Test("setting the toast already on screen again changes nothing a view could observe")
    func repeatedSetPublishesNothing() {
        let presenter = DSToastPresenter()
        let owner = TestID.uuid()
        let toast = DSToastMessage.success(TestToast.copied)
        let changed = ChangeFlag()
        withObservationTracking {
            presenter.set(toast, owner: owner)
        } onChange: {
            changed.value = true
        }
        withObservationTracking {
            presenter.set(toast, owner: owner)
            presenter.set(nil, owner: TestID.uuid())
        } onChange: {
            changed.value = true
        }
        presenter.set(toast, owner: owner)
        #expect(!changed.value)
    }

    @Test("a screen pushed over the one that raised the toast takes over drawing it, and gives it back on pop")
    func topmostScreenDrawsTheToast() {
        let presenter = DSToastPresenter()
        let list = TestID.uuid()
        let pushed = TestID.uuid()
        let toast = DSToastMessage.success("Opens at launch")

        presenter.didAppear(list)
        presenter.set(toast, owner: list)
        #expect(presenter.topOwner == list)
        #expect(presenter.visibleMessage == toast)

        presenter.didAppear(pushed)
        presenter.didDisappear(list)
        #expect(presenter.topOwner == pushed)
        #expect(presenter.visibleMessage == toast)

        presenter.didDisappear(pushed)
        presenter.didAppear(list)
        #expect(presenter.topOwner == list)
        #expect(presenter.visibleMessage == toast)
    }

    @Test("a control that raises a toast leaves the drawing to the screen around it")
    func controlLeavesDrawingToItsScreen() {
        let presenter = DSToastPresenter()
        let screen = TestID.uuid()
        let toast = DSToastMessage.success(TestToast.copied)
        presenter.didAppear(screen)
        presenter.set(toast, owner: TestID.uuid())
        #expect(presenter.topOwner == screen)
        #expect(presenter.visibleMessage == toast)
    }

    @Test("a page that leaves does not take the clearance of the card on the page that follows")
    func leavingPageKeepsTheNextClearance() {
        let presenter = DSToastPresenter()
        let list = TestID.uuid()
        let folder = TestID.uuid()
        presenter.setAccessory(list, height: 80)
        presenter.setAccessory(folder, height: 60)
        presenter.setAccessory(list, height: nil)
        #expect(presenter.accessoryHeight == 60)
        presenter.setAccessory(folder, height: nil)
        #expect(presenter.accessoryHeight == .zero)
    }

    @Test("a select bar that leaves late does not take the clearance of the bar that replaced it")
    func leavingSelectBarKeepsTheNextClearance() {
        let presenter = DSToastPresenter()
        let leaving = TestID.uuid()
        let shown = TestID.uuid()
        presenter.setPanel(leaving, height: 80)
        presenter.setPanel(shown, height: 60)
        presenter.setPanel(leaving, height: nil)
        #expect(presenter.panelHeight == 60)
        presenter.setPanel(shown, height: nil)
        #expect(presenter.panelHeight == .zero)
    }

    @Test("a toast that asks for the host is drawn there only while a host is mounted, so it stays put across pushes")
    func hostDrawsItsToastsOnly() {
        let presenter = DSToastPresenter()
        let list = TestID.uuid()
        let pushed = TestID.uuid()
        presenter.didAppear(list)
        presenter.set(.success("Opens at launch"), owner: list, placement: .host, inset: 40)
        #expect(!presenter.isDrawnByHost)

        let host = TestID.uuid()
        presenter.hostAppeared(host)
        #expect(presenter.isDrawnByHost)
        #expect(presenter.visibleInset == 40)

        presenter.didAppear(pushed)
        presenter.didDisappear(list)
        #expect(presenter.isDrawnByHost)

        presenter.hostDisappeared(host)
        #expect(!presenter.isDrawnByHost)
    }

    @Test("a rebuilt main screen keeps drawing toasts after the one it replaced leaves")
    func replacedHostLeavesTheNewOneDrawing() {
        let presenter = DSToastPresenter()
        let replaced = TestID.uuid()
        let list = TestID.uuid()
        presenter.didAppear(list)
        presenter.set(.success(TestToast.copied), owner: list, placement: .host)
        presenter.hostAppeared(replaced)
        presenter.hostAppeared(TestID.uuid())
        presenter.hostDisappeared(replaced)
        #expect(presenter.isDrawnByHost)
    }

    @Test("dismissing a toast removes it even when the screen that raised it can no longer clear its own state")
    func dismissRemovesAnOrphanedToast() {
        let presenter = DSToastPresenter()
        let raiser = TestID.uuid()
        presenter.didAppear(raiser)
        presenter.set(.success(TestToast.saved), owner: raiser)
        #expect(presenter.visibleMessage != nil)

        presenter.dismissVisible()
        #expect(presenter.visibleMessage == nil)
    }

    @Test("a toast that stays on its screen is never drawn by the host")
    func screenToastsStayOnTheirScreen() {
        let presenter = DSToastPresenter()
        let owner = TestID.uuid()
        presenter.hostAppeared(TestID.uuid())
        presenter.set(.success(TestToast.copied), owner: owner, placement: .screen)
        #expect(!presenter.isDrawnByHost)
    }

    @Test("a screen that is gone takes its toast with it")
    func forgettingAScreenClearsItsToast() {
        let presenter = DSToastPresenter()
        let owner = TestID.uuid()
        presenter.didAppear(owner)
        presenter.set(.success(TestToast.copied), owner: owner)

        presenter.forget(owner)

        #expect(presenter.visibleMessage == nil)
        #expect(presenter.topOwner == nil)
    }

    @Test("dismissing from the top screen clears the message of the screen that raised it")
    func dismissReachesTheRaisingScreen() {
        let presenter = DSToastPresenter()
        let owner = TestID.uuid()
        let dismissed = ChangeFlag()
        presenter.set(.success(TestToast.copied), owner: owner, dismiss: { dismissed.value = true })

        presenter.dismissVisible()

        #expect(dismissed.value)
    }

    @Test("a new toast waits for the current one to leave")
    func newToastWaitsForCurrent() async {
        let presenter = DSToastPresenter()
        let owner = TestID.uuid()
        let first = DSToastMessage.success(TestToast.copied)
        let second = DSToastMessage.success("Ready to move")
        presenter.set(first, owner: owner)
        presenter.set(second, owner: owner)
        #expect(presenter.visibleID == nil)
        await presenter.swapTask?.value
        #expect(presenter.visibleID == second.id)
    }

    @Test("toasts from different screens never show together")
    func differentOwnersSwap() async {
        let presenter = DSToastPresenter()
        let first = DSToastMessage.success("Sync completed")
        let second = DSToastMessage.failure("Could not copy")
        presenter.set(first, owner: TestID.uuid())
        presenter.set(second, owner: TestID.uuid())
        #expect(presenter.visibleID == nil)
        await presenter.swapTask?.value
        #expect(presenter.visibleID == second.id)
    }

    @Test("a toast still set underneath returns once the newer one clears")
    func pendingToastReturns() async {
        let presenter = DSToastPresenter()
        let progressOwner = TestID.uuid()
        let otherOwner = TestID.uuid()
        let progress = DSToastMessage.progress("Extracting…")
        let success = DSToastMessage.success(TestToast.copied)
        presenter.set(progress, owner: progressOwner)
        presenter.set(success, owner: otherOwner)
        await presenter.swapTask?.value
        #expect(presenter.visibleID == success.id)
        presenter.set(nil, owner: otherOwner)
        #expect(presenter.visibleID == nil)
        await presenter.swapTask?.value
        #expect(presenter.visibleID == progress.id)
    }

    @Test("a progress toast rebuilt from the same text stays on screen without a swap")
    func rebuiltProgressStaysVisible() {
        let presenter = DSToastPresenter()
        let owner = TestID.uuid()
        presenter.set(.progress("Moving…"), owner: owner)
        presenter.set(.progress("Moving…"), owner: owner)
        #expect(presenter.visibleID == DSToastMessage.progress("Moving…").id)
        #expect(presenter.swapTask == nil)
    }

    @Test("a progress toast with new text swaps in")
    func progressWithNewTextSwaps() async {
        let presenter = DSToastPresenter()
        let owner = TestID.uuid()
        presenter.set(.progress("Moving…"), owner: owner)
        presenter.set(.progress("Copying…"), owner: owner)
        #expect(presenter.visibleID == nil)
        await presenter.swapTask?.value
        #expect(presenter.visibleID == DSToastMessage.progress("Copying…").id)
    }

    @Test("brief toasts with the same text stay distinct, so each gets its own timer")
    func briefToastsWithSameTextDiffer() {
        #expect(DSToastMessage.success(TestToast.copied) != DSToastMessage.success(TestToast.copied))
        #expect(DSToastMessage.failure("Could not copy") != DSToastMessage.failure("Could not copy"))
    }
}

private final class ChangeFlag: @unchecked Sendable {
    var value = false
}
