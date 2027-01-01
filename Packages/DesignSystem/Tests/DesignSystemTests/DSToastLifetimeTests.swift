@testable import DesignSystem
import SwiftUI
import Testing
import TestUtils

@MainActor
@Suite("DSToastMessage lifetime")
struct DSToastLifetimeTests {
    @Test("a plain confirmation is brief and a message with an action leaves time to use it")
    func confirmationAndAction() {
        #expect(DSToastMessage.success(TestToast.saved).dismissDelay == DSToastMessage.confirmationDelay)
        #expect(DSToastMessage.success(TestToast.moved, actionTitle: "Undo", action: {}).dismissDelay == DSToastMessage
            .actionDelay)
        #expect(DSToastMessage.notice("Careful", reason: nil, style: .warning).dismissDelay == DSToastMessage
            .confirmationDelay)
    }

    @Test("a failure stays until the person closes it, with or without an action")
    func failureStays() {
        #expect(DSToastMessage.failure("Couldn't save").dismissDelay == nil)
        #expect(DSToastMessage.failure("Couldn't save", actionTitle: "Try Again", action: {}).dismissDelay == nil)
        #expect(DSToastMessage.notice("Failed", reason: nil, style: .failure).dismissDelay == nil)
    }

    @Test("progress stays until its owner clears it")
    func progressStays() {
        #expect(DSToastMessage.progress(TestToast.compressing).dismissDelay == nil)
    }

    @Test("an action title without an action closure still counts as a plain message")
    func titleWithoutActionIsPlain() {
        #expect(DSToastMessage.success("Done", actionTitle: "Open").dismissDelay == DSToastMessage.confirmationDelay)
    }
}
