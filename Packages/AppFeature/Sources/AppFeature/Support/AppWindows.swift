import ComposableArchitecture
import Localization
#if os(macOS)
    import AppKit
#endif

struct AppWindows: Sendable {
    var bringMainWindowForward: @MainActor @Sendable () -> Void
}

extension AppWindows: DependencyKey {
    static let liveValue = AppWindows(bringMainWindowForward: {
        #if os(macOS)
            NSApp.activate(ignoringOtherApps: true)
            NSApp.windows.first { $0.isVisible && $0.canBecomeMain && $0.title != L10n.Menu.about }?
                .makeKeyAndOrderFront(nil)
        #endif
    })

    static let testValue = AppWindows(bringMainWindowForward: {})
}

extension DependencyValues {
    var appWindows: AppWindows {
        get { self[AppWindows.self] }
        set { self[AppWindows.self] = newValue }
    }
}
