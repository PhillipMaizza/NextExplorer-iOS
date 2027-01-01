import Dependencies
import DesignSystem
import Foundation

struct PasteboardClient: Sendable {
    var copy: @MainActor @Sendable (String) -> Void
}

extension PasteboardClient: DependencyKey {
    static let liveValue = PasteboardClient(copy: { PlatformPasteboard.copy($0) })
    static let testValue = PasteboardClient(copy: { _ in })
}

extension DependencyValues {
    var pasteboard: PasteboardClient {
        get { self[PasteboardClient.self] }
        set { self[PasteboardClient.self] = newValue }
    }
}
