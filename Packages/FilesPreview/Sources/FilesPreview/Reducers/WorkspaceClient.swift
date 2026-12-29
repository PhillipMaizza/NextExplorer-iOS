#if os(macOS)
    import AppKit
    import ComposableArchitecture
    import Foundation

    @DependencyClient
    struct WorkspaceClient {
        var apps: @MainActor @Sendable (_ fileName: String) -> MacOpenWithApps = { _ in
            MacOpenWithApps(preferred: nil, all: [])
        }

        var open: @MainActor @Sendable (_ copyOf: URL, _ name: String, _ app: URL?) async throws -> Void
        var print: @MainActor @Sendable (_ url: URL, _ kind: PreviewPrintKind) async throws -> Void
        var readText: @Sendable (_ url: URL) async throws -> String
    }

    extension WorkspaceClient: DependencyKey {
        static let testValue = WorkspaceClient()

        static let liveValue = WorkspaceClient(
            apps: { MacOpenWithApp.apps(forFileNamed: $0) },
            open: { source, name, app in
                let url = try await MacOpenWithCopy.make(from: source, named: name)
                if let app {
                    _ = try await NSWorkspace.shared.open(
                        [url],
                        withApplicationAt: app,
                        configuration: NSWorkspace.OpenConfiguration()
                    )
                } else if !NSWorkspace.shared.open(url) {
                    throw CocoaError(.fileReadUnknown)
                }
            },
            print: { url, kind in try await MacOpenWithFile.print(url, as: kind) },
            readText: { try await MacOpenWithFile.readText(at: $0) }
        )
    }

    extension DependencyValues {
        var workspaceClient: WorkspaceClient {
            get { self[WorkspaceClient.self] }
            set { self[WorkspaceClient.self] = newValue }
        }
    }
#endif
