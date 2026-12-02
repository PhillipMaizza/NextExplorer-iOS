@testable import FilesFeature
import Testing

struct ViewStateMachineTests {
    @Test("The player chrome reads as one state", arguments: [
        (PlayerChromeStage.controlsShown, true, false),
        (.controlsHidden, false, false),
        (.blockedByClientCertificate, false, true),
    ])
    func playerReadings(stage: PlayerChromeStage, areControlsVisible: Bool, isBlocked: Bool) {
        #expect(stage.areControlsVisible == areControlsVisible)
        #expect(stage.isBlockedByClientCertificate == isBlocked)
    }

    @Test("A tap flips the controls, never past a blocked stream", arguments: [
        (PlayerChromeStage.controlsShown, PlayerChromeStage.controlsHidden),
        (.controlsHidden, .controlsShown),
        (.blockedByClientCertificate, .blockedByClientCertificate),
    ])
    func playerTap(from: PlayerChromeStage, expected: PlayerChromeStage) {
        var stage = from
        stage.toggleControls()
        #expect(stage == expected)
    }

    @Test("Play or pause brings hidden controls back and leaves the rest", arguments: [
        (PlayerChromeStage.controlsShown, PlayerChromeStage.controlsShown),
        (.controlsHidden, .controlsShown),
        (.blockedByClientCertificate, .blockedByClientCertificate),
    ])
    func playerPlayback(from: PlayerChromeStage, expected: PlayerChromeStage) {
        var stage = from
        stage.playbackChanged()
        #expect(stage == expected)
    }

    @Test("Each appear checks the stream again and unblocks a clear one", arguments: [
        (PlayerChromeStage.controlsShown, true, PlayerChromeStage.blockedByClientCertificate),
        (.controlsHidden, true, .blockedByClientCertificate),
        (.blockedByClientCertificate, true, .blockedByClientCertificate),
        (.controlsShown, false, .controlsShown),
        (.controlsHidden, false, .controlsHidden),
        (.blockedByClientCertificate, false, .controlsShown),
    ])
    func playerStreamChecked(from: PlayerChromeStage, isBlocked: Bool, expected: PlayerChromeStage) {
        var stage = from
        stage.streamChecked(isBlocked: isBlocked)
        #expect(stage == expected)
    }

    @Test("The sidebar settles on a squeeze first, then the saved choice", arguments: [
        (false, false, SidebarDisplay.expanded),
        (false, true, .rail),
        (true, false, .squeezedToRail),
        (true, true, .squeezedToRail),
    ])
    func sidebarSettled(isSqueezed: Bool, isCompact: Bool, expected: SidebarDisplay) {
        #expect(SidebarDisplay.settled(isSqueezed: isSqueezed, isCompact: isCompact) == expected)
    }

    @Test("Every sidebar display but expanded is the rail", arguments: [
        (SidebarDisplay.expanded, false),
        (.rail, true),
        (.squeezedToRail, true),
    ])
    func sidebarRail(display: SidebarDisplay, isRail: Bool) {
        #expect(display.isRail == isRail)
    }

    @Test("The tip jar window that took the prompt shows the sheet, then keeps the toast", arguments: [
        (TipJarOwnership.elsewhere, true, true, TipJarOwnership.sheet),
        (.elsewhere, true, false, .elsewhere),
        (.elsewhere, false, false, .elsewhere),
        (.sheet, true, true, .sheet),
        (.sheet, true, false, .elsewhere),
        (.sheet, false, false, .toast),
        (.toast, true, true, .sheet),
        (.toast, true, false, .elsewhere),
        (.toast, false, false, .toast),
    ])
    func tipJarPrompt(from: TipJarOwnership, isPending: Bool, isOwner: Bool, expected: TipJarOwnership) {
        var ownership = from
        ownership.promptChanged(isPending: isPending, isOwner: isOwner)
        #expect(ownership == expected)
        #expect(ownership.showsSheet == (expected == .sheet))
        #expect(ownership.showsToast == (expected != .elsewhere))
    }
}
