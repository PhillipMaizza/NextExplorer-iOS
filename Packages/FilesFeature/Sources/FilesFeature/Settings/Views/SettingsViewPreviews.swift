import ComposableArchitecture
import CoreModels
import FilesClient
import SwiftUI

@MainActor
private func settingsPreview(
    configureClient: @Sendable (inout FilesClient) -> Void = { _ in }
) -> some View {
    let state = SettingsFeature.State.preview
    var client = FilesClient.previewValue
    configureClient(&client)
    return SettingsView(
        store: Store(initialState: state) {
            SettingsFeature()
        } withDependencies: {
            $0.filesClient = client
        }
    )
}

#Preview {
    settingsPreview()
}

#Preview("Accounts: multiple") {
    @Shared(.inMemory(AccountSummary.sharedKey)) var accounts: [AccountSummary] = []
    $accounts.withLock {
        $0 = [
            AccountSummary(
                id: "a",
                username: User.preview.username,
                serverURL: URL(string: "https://home.example.com") ?? URL(fileURLWithPath: "/"),
                isActive: true
            ),
            AccountSummary(
                id: "b",
                username: "work",
                serverURL: URL(string: "https://files.acme.example.net") ?? URL(fileURLWithPath: "/"),
                isActive: false
            ),
        ]
    }
    return settingsPreview()
}

#Preview("Server storage: off") {
    settingsPreview {
        $0.serverFeatures = { _ in ServerFeatures(isVolumeUsageEnabled: false) }
    }
}

#Preview("Server storage: loading") {
    settingsPreview {
        $0.fetchUsage = { _, _ in
            try? await Task.sleep(for: .seconds(30))
            return StorageUsage()
        }
    }
}

#Preview("Server storage: filling up") {
    settingsPreview {
        $0.fetchUsage = { _, path in
            StorageUsage(path: path, size: 78_000_000_000, free: 22_000_000_000, total: 100_000_000_000)
        }
    }
}

#Preview("Server storage: nearly full") {
    settingsPreview {
        $0.fetchUsage = { _, path in
            StorageUsage(path: path, size: 96_000_000_000, free: 4_000_000_000, total: 100_000_000_000)
        }
    }
}
