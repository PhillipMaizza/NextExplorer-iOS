import ComposableArchitecture
import Localization
#if os(macOS)
    import AppKit
#endif

public struct MainWindowClient: Sendable {
    var bringForward: @MainActor @Sendable () -> Void
    public var activateAndBringForward: @MainActor @Sendable () -> Void
}

extension MainWindowClient: DependencyKey {
    public static let testValue = MainWindowClient(bringForward: {}, activateAndBringForward: {})

    #if os(macOS)
        public static let liveValue = MainWindowClient(
            bringForward: {
                NSApp.windows
                    .first { $0.isVisible && $0.canBecomeMain && $0 !== NSApp.keyWindow && $0.title != L10n.Menu.about
                    }?
                    .makeKeyAndOrderFront(nil)
            },
            activateAndBringForward: {
                NSApp.activate(ignoringOtherApps: true)
                NSApp.windows.first { $0.isVisible && $0.canBecomeMain && $0.title != L10n.Menu.about }?
                    .makeKeyAndOrderFront(nil)
            }
        )
    #else
        public static let liveValue = MainWindowClient(bringForward: {}, activateAndBringForward: {})
    #endif
}

public extension DependencyValues {
    var mainWindow: MainWindowClient {
        get { self[MainWindowClient.self] }
        set { self[MainWindowClient.self] = newValue }
    }
}
