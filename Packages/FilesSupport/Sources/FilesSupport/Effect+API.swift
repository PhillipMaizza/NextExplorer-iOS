import ComposableArchitecture
import FilesClient
import SwiftUI

public extension Effect where Action: Sendable {
    /// One request that answers with an action carrying its result. A newer call under the same id
    /// replaces one still running. A cancelled call answers with nothing, since leaving the screen
    /// is not a failure.
    static func api<Value: Sendable>(
        cancelID: some Hashable & Sendable,
        operation: @escaping @Sendable () async throws -> Value,
        response: @escaping @Sendable (Result<Value, FilesClientError>) -> Action,
        animation: Animation? = nil
    ) -> Effect<Action> {
        .run { send in
            try await send(response(apiResult(operation)), animation: animation)
        }
        .cancellable(id: cancelID, cancelInFlight: true)
    }
}
