import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import SwiftUI

/// The Server tools pane: the optional programs the server found, read only.
public struct RegularServerToolsPane: View {
    let store: StoreOf<ServerToolsFeature>

    public init(store: StoreOf<ServerToolsFeature>) {
        self.store = store
    }

    public var body: some View {
        RegularAdminPane(
            isUnavailable: false,
            unavailableMessage: "",
            failureMessage: store.phase.errorMessage,
            isLoadingFirstTime: store.phase == .loading,
            onAppear: { store.send(.onAppear) }
        ) {
            FormGroup {
                ForEach(store.tools) { tool in
                    RegularServerToolRow(tool: tool)
                }
            }
        }
    }
}

private struct RegularServerToolRow: View {
    let tool: ServerCapability

    var body: some View {
        HStack(spacing: .space12) {
            tool.status.icon
                .imageScale(.medium)
                .foregroundStyle(tool.status.tint)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: .space2) {
                Text(tool.name)
                    .type(.body2(.regular))
                    .monospaced()
                if let detail = tool.detail {
                    Text(detail).type(.body3(.regular), style: .secondary)
                }
            }
            Spacer(minLength: .space8)
            DSChip(text: tool.statusTitle, tone: tool.status.tone)
        }
        .padding(.horizontal, .space16)
        .padding(.vertical, .space8)
        .frame(minHeight: .size64)
        .accessibilityElement(children: .combine)
    }
}

private extension ServerCapability.Status {
    var icon: Image {
        switch self {
        case .installed: IconKit.checkmarkCircleFill
        case .missing: IconKit.closeCircle
        case .notUsed: IconKit.removeCircle
        }
    }

    var tint: Color {
        switch self {
        case .installed: .positive
        case .missing: .negative
        case .notUsed: .tertiaryText
        }
    }

    var tone: DSChip.Tone {
        switch self {
        case .installed: .green
        case .missing: .red
        case .notUsed: .gray
        }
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
