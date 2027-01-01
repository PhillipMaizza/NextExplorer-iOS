import Dependencies
import DependenciesMacros
import Foundation

@DependencyClient
public struct PickedFileClient: Sendable {
    public var read: @Sendable (_ url: URL, _ maxBytes: Int?) async -> Data?
}

extension PickedFileClient: DependencyKey {
    public static let liveValue = PickedFileClient(read: { url, maxBytes in
        let isScoped = url.startAccessingSecurityScopedResource()
        defer {
            if isScoped {
                url.stopAccessingSecurityScopedResource()
            }
        }
        if let maxBytes {
            guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= maxBytes else {
                return nil
            }
        }
        return try? Data(contentsOf: url)
    })
    public static let testValue = PickedFileClient()
}

public extension DependencyValues {
    var pickedFile: PickedFileClient {
        get { self[PickedFileClient.self] }
        set { self[PickedFileClient.self] = newValue }
    }
}
