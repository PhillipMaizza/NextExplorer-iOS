import SwiftUI
#if os(iOS)
    import UIKit
#else
    import AppKit
#endif

@MainActor
enum AssistiveReading {
    static var isRunning: Bool {
        #if os(iOS)
            UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning
        #else
            NSWorkspace.shared.isVoiceOverEnabled || NSWorkspace.shared.isSwitchControlEnabled
        #endif
    }
}

public extension View {
    func announcesError(_ error: String?) -> some View {
        task(id: error) {
            guard let error else { return }
            AccessibilityNotification.Announcement(error).post()
        }
    }
}
