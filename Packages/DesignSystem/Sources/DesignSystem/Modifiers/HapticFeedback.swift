import AppStorageKeys
import SwiftUI
#if os(iOS)
    import UIKit
#endif

public enum HapticFeedback: Sendable {
    case selection
    case success
    case error

    @MainActor
    fileprivate func play() {
        #if os(iOS)
            switch self {
            case .selection: UISelectionFeedbackGenerator().selectionChanged()
            case .success: UINotificationFeedbackGenerator().notificationOccurred(.success)
            case .error: UINotificationFeedbackGenerator().notificationOccurred(.error)
            }
        #endif
    }
}

private struct HapticFeedbackModifier<T: Equatable>: ViewModifier {
    /// Mirrors the same key `SettingsView`'s "Haptics" toggle writes: read live here
    /// rather than threaded through the environment, so every call site stays a plain
    /// one line modifier.
    @AppStorage(AppStorageKeys.hapticsEnabled) private var isHapticsEnabled = true

    let feedback: HapticFeedback
    let trigger: T
    let condition: (T, T) -> Bool

    func body(content: Content) -> some View {
        let isHapticsEnabled = isHapticsEnabled
        content.onChange(of: trigger) { oldValue, newValue in
            if isHapticsEnabled, condition(oldValue, newValue) {
                feedback.play()
            }
        }
    }
}

public extension View {
    /// Plays through UIKit, never `.sensoryFeedback`: that one crashes on iPad when its view goes away in the
    /// same update as the trigger. Respects the user's "Haptics" setting, so every haptic goes through this.
    func hapticFeedback(_ feedback: HapticFeedback, trigger: some Equatable) -> some View {
        modifier(HapticFeedbackModifier(feedback: feedback, trigger: trigger, condition: { _, _ in true }))
    }

    /// As above, but only plays when `condition` returns true for the old/new trigger value.
    func hapticFeedback<T: Equatable>(
        _ feedback: HapticFeedback,
        trigger: T,
        condition: @escaping (T, T) -> Bool
    ) -> some View {
        modifier(HapticFeedbackModifier(feedback: feedback, trigger: trigger, condition: condition))
    }
}
