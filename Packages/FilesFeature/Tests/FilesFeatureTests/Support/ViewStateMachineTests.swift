@testable import FilesFeature
@testable import FilesSettings
@testable import FilesSupport
import Testing

struct ViewStateMachineTests {
    @Test("The sidebar settles on a squeeze first, then the saved choice", arguments: [
        (false, false, SidebarDisplay.expanded),
        (false, true, .rail),
        (true, false, .squeezedToRail),
        (true, true, .squeezedToRail),
    ])
    func sidebarSettled(isSqueezed: Bool, isCompact: Bool, expected: SidebarDisplay) {
        #expect(SidebarDisplay.settled(isSqueezed: isSqueezed, isCompact: isCompact) == expected)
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
