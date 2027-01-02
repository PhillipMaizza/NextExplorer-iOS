import Dependencies
import DependenciesMacros
import Foundation
import NXTFoundation

public enum PickedFileError: Error, Equatable, Sendable {
    case tooLarge
    case unreadable
}

@DependencyClient
public struct PickedFileClient: Sendable {
    public var read: @Sendable (_ url: URL, _ maxBytes: Int?) async throws -> Data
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
            guard let size = url.fileByteCount else { throw PickedFileError.unreadable }
            guard size <= Int64(maxBytes) else { throw PickedFileError.tooLarge }
        }
        guard let data = try? Data(contentsOf: url) else { throw PickedFileError.unreadable }
        return data
    })
    public static let testValue = PickedFileClient()
}

public extension DependencyValues {
    var pickedFile: PickedFileClient {
        get { self[PickedFileClient.self] }
        set { self[PickedFileClient.self] = newValue }
    }
}
