#if os(macOS)
    import AppKit
    import ComposableArchitecture
    import DependenciesMacros
    import Foundation

    @DependencyClient
    struct MacLocalFileClient: Sendable {
        var perform: @MainActor @Sendable (
            _ action: MacLocalFileAction,
            _ resolve: @escaping @Sendable () -> URL?
        ) -> Void
    }

    extension MacLocalFileClient: DependencyKey {
        static let testValue = MacLocalFileClient()

        static let liveValue = MacLocalFileClient { action, resolve in
            @Dependency(\.saveLocationPicker) var saveLocationPicker
            let picker = saveLocationPicker
            let window = NSApp.keyWindow
            let anchor = window.map { NSRect(origin: $0.mouseLocationOutsideOfEventStream, size: .zero) }
            Task {
                guard let url = await Task.detached(priority: .userInitiated, operation: resolve).value else {
                    NSSound.beep()
                    return
                }
                switch action {
                case .share:
                    guard let view = window?.contentView, let anchor else { return }
                    NSSharingServicePicker(items: [url]).show(relativeTo: anchor, of: view, preferredEdge: .minY)
                case .copy:
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.writeObjects([url as NSURL])
                case .save:
                    guard let destination = await picker.chooseFile(url.lastPathComponent) else { return }
                    let copied: Void? = try? await Task.detached(priority: .userInitiated) {
                        try MacDownloadSaving.copy(url, to: destination)
                    }.value
                    if copied == nil {
                        NSSound.beep()
                    }
                }
            }
        }
    }

    public extension MacLocalFileAction {
        static func performer(resolving resolve: @escaping @Sendable () -> URL?)
            -> @MainActor (MacLocalFileAction) -> Void
        {
            @Dependency(\.macLocalFile) var macLocalFile
            return { macLocalFile.perform($0, resolve) }
        }
    }

    extension DependencyValues {
        var macLocalFile: MacLocalFileClient {
            get { self[MacLocalFileClient.self] }
            set { self[MacLocalFileClient.self] = newValue }
        }
    }
#endif
