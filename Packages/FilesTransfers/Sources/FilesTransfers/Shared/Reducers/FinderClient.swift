import ComposableArchitecture
import Foundation
#if os(macOS)
    import AppKit
#endif

@DependencyClient
struct FinderClient {
    var reveal: @MainActor @Sendable (URL) -> Void
}

extension FinderClient: DependencyKey {
    static let testValue = FinderClient()

    static let liveValue = FinderClient { url in
        #if os(macOS)
            NSWorkspace.shared.activateFileViewerSelecting([url])
        #endif
    }
}

extension DependencyValues {
    var finder: FinderClient {
        get { self[FinderClient.self] }
        set { self[FinderClient.self] = newValue }
    }
}
