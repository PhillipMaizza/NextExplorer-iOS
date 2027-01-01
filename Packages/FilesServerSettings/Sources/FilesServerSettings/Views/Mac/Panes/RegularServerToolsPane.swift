import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

private enum Metrics {
    static let columns = [GridItem(.adaptive(minimum: .dialogWidthSmall), spacing: .space16)]
}

/// The Server tools pane: the optional programs the server found, read only.
public struct RegularServerToolsPane: View {
    let store: StoreOf<ServerToolsFeature>

    public init(store: StoreOf<ServerToolsFeature>) {
        self.store = store
    }

    public var body: some View {
        RegularAdminPane(
            isUnavailable: store.isUnavailable,
            unavailableMessage: L10n.ServerTools.unavailable,
            failureMessage: store.phase.errorMessage,
            isLoadingFirstTime: store.phase == .loading,
            onAppear: { store.send(.onAppear) }
        ) {
            LazyVGrid(columns: Metrics.columns, alignment: .leading, spacing: .space16) {
                ForEach(store.phase == .loading ? ServerSettingsPlaceholder.tools : store.tools) { tool in
                    RegularServerToolCard(tool: tool)
                }
            }
        }
    }
}

private struct RegularServerToolCard: View {
    let tool: ServerCapability

    var body: some View {
        VStack(alignment: .leading, spacing: .space8) {
            HStack(spacing: .space8) {
                Text(tool.displayName)
                    .type(.body2(.semibold))
                Spacer(minLength: .space8)
                DSChip(text: tool.statusTitle, tone: tool.status.tone)
            }
            if let purpose = tool.program?.purpose {
                Text(purpose)
                    .type(.body3(.regular))
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let detail = tool.cardDetail {
                Text(detail)
                    .type(.body3(.regular), style: .secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.space16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .regularGroupedRows()
        .accessibilityElement(children: .combine)
    }
}

private extension ServerCapability {
    var cardDetail: String? {
        let formats = missingFormats.isEmpty
            ? nil
            : L10n.ServerTools.cannotOpenFormats(missingFormats.formatted(.list(type: .and)))
        let source = installedVersion ?? (status == .missing ? installPackage.map(L10n.ServerTools.package) : nil)
        let parts = [source, formats].compactMap(\.self)
        return parts.isEmpty ? nil : parts.joined(separator: InspectorMetrics.separator)
    }
}

#if os(macOS)
    #Preview("Server tools") {
        RegularServerToolsPane(
            store: Store(initialState: {
                var state = ServerToolsFeature.State(serverURL: ServerSettingsPreview.serverURL)
                state.tools = [
                    ServerCapability(name: "ffmpeg", isAvailable: true, version: "7.1"),
                    ServerCapability(name: "ripgrep", isAvailable: false, installPackage: "ripgrep"),
                    ServerCapability(name: "rsync", isAvailable: false, isUsed: false),
                ]
                state.phase = .loaded
                return state
            }()) { ServerToolsFeature() }
        )
        .previewCanvas(.settingsPane)
    }

    #Preview("Server tools, loading") {
        RegularServerToolsPane(
            store: Store(initialState: {
                var state = ServerToolsFeature.State(serverURL: ServerSettingsPreview.serverURL)
                state.phase = .loading
                return state
            }()) { ServerToolsFeature() }
        )
        .previewCanvas(.settingsPane)
    }

    #Preview("Server tools, failed") {
        RegularServerToolsPane(
            store: Store(initialState: {
                var state = ServerToolsFeature.State(serverURL: ServerSettingsPreview.serverURL)
                state.phase = .failed(ServerSettingsPreview.errorMessage)
                return state
            }()) { ServerToolsFeature() }
        )
        .previewCanvas(.settingsPane)
    }
#endif
