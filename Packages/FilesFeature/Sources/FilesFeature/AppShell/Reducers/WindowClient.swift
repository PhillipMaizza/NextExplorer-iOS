#if os(macOS)
    import AppKit
    import ComposableArchitecture

    @DependencyClient
    struct WindowClient {
        var titleBarDoubleClicked: @MainActor @Sendable () -> Void
    }

    extension WindowClient: DependencyKey {
        static let testValue = WindowClient()

        static let liveValue = WindowClient(
            titleBarDoubleClicked: {
                guard let window = NSApp.keyWindow else { return }
                switch UserDefaults.standard.string(forKey: "AppleActionOnDoubleClick") {
                case "Minimize": window.miniaturize(nil)
                case "None": break
                default: window.zoom(nil)
                }
            }
        )
    }

    extension DependencyValues {
        var window: WindowClient {
            get { self[WindowClient.self] }
            set { self[WindowClient.self] = newValue }
        }
    }
#endif
