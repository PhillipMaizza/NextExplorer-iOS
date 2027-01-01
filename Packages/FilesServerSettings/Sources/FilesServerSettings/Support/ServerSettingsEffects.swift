import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import Foundation
import SwiftUI

extension DataPhase {
    /// A page that already shows its form stays on it while it reads again, so a reload never
    /// brings the spinner or a failure card over what is being edited.
    mutating func beginReload() {
        if self != .loaded {
            self = .loading
        }
    }
}

extension Effect where Action: Sendable {
    /// Reads the settings with the server's feature flags, which may fail without failing the read.
    static func loadSnapshot(
        _ filesClient: FilesClient,
        serverURL: URL,
        cancelID: some Hashable & Sendable,
        response: @escaping @Sendable (Result<ServerSettingsSnapshot, FilesClientError>) -> Action
    ) -> Effect<Action> {
        .api(
            cancelID: cancelID,
            operation: { try await ServerSettingsSnapshot.load(filesClient, serverURL: serverURL) },
            response: response
        )
    }

    /// Reads the settings alone.
    static func loadSettings(
        _ filesClient: FilesClient,
        serverURL: URL,
        cancelID: some Hashable & Sendable,
        response: @escaping @Sendable (Result<SystemSettings, FilesClientError>) -> Action
    ) -> Effect<Action> {
        .api(
            cancelID: cancelID,
            operation: { try await filesClient.fetchSystemSettings(serverURL) },
            response: response
        )
    }

    /// Sends a patch and answers with the one section the server echoed back, and stops a read in
    /// flight so its older answer cannot land over what was just saved.
    static func saveSettings<Saved: Sendable>(
        _ filesClient: FilesClient,
        serverURL: URL,
        save: SettingsSave<Saved>,
        response: @escaping @Sendable (Result<Saved, FilesClientError>) -> Action
    ) -> Effect<Action> {
        .merge(
            .cancel(id: save.cancelLoad),
            .api(
                cancelID: save.cancelSave,
                operation: {
                    var patch = save.patch
                    if let patchOverCurrent = save.patchOverCurrent {
                        patch = try await patchOverCurrent(filesClient.fetchSystemSettings(serverURL))
                    }
                    let echoed = try await filesClient.updateSystemSettings(serverURL, patch)
                    guard let saved = save.section(echoed) else {
                        throw FilesClientError.decoding(save.missingMessage)
                    }
                    return saved
                },
                response: response
            )
        )
    }
}

struct SettingsSave<Saved: Sendable> {
    let patch: SystemSettingsPatch
    var patchOverCurrent: (@Sendable (SystemSettings) -> SystemSettingsPatch)?
    let section: @Sendable (SystemSettings) -> Saved?
    let missingMessage: String
    let cancelLoad: any Hashable & Sendable
    let cancelSave: any Hashable & Sendable
}
