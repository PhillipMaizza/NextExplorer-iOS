import ComposableArchitecture
import SwiftUI

/// Sign in buttons wait for a keyboard to finish dismissing before they act: the dismiss
/// reflow and the button's collapse morph fighting over the same frames swallow the spinner.
enum LoginKeyboard {
    /// A Mac has no on screen keyboard, so there is no dismiss to wait out.
    private static var isSoftware: Bool {
        #if os(iOS)
            true
        #else
            false
        #endif
    }

    @MainActor
    static func submit(
        _ submission: LoginFormFeature.KeyboardSubmission,
        to store: StoreOf<LoginFormFeature>,
        afterDismissing wasFocused: Bool
    ) {
        store.send(isSoftware && wasFocused ? .submitAfterKeyboardDismissed(submission) : submission.action)
    }
}
