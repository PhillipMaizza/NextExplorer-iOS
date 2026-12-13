import ComposableArchitecture
import Localization
#if os(macOS)
    import AppKit
#endif

struct MainWindowClient {
    var bringForward: @MainActor @Sendable () -> Void
}

extension MainWindowClient: DependencyKey {
    static let testValue = MainWindowClient(bringForward: {})

    #if os(macOS)
        static let liveValue = MainWindowClient(bringForward: {
            NSApp.windows
                .first { $0.isVisible && $0.canBecomeMain && $0 !== NSApp.keyWindow && $0.title != L10n.Menu.about
                }?
                .makeKeyAndOrderFront(nil)
        })
    #else
        static let liveValue = MainWindowClient(bringForward: {})
    #endif
}

extension DependencyValues {
    var mainWindow: MainWindowClient {
        get { self[MainWindowClient.self] }
        set { self[MainWindowClient.self] = newValue }
    }
}
