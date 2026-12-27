import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

/// What one program row says under its name: the version it printed, or what an admin needs to
/// install it. Shared by the iOS page and the Mac pane.
extension ServerCapability {
    enum Status: Comparable {
        case missing, installed, notUsed

        var textStyle: Typography.TextStyle {
            switch self {
            case .missing: .error
            case .installed, .notUsed: .secondary
            }
        }

        var tone: DSChip.Tone {
            switch self {
            case .missing: .red
            case .installed: .green
            case .notUsed: .gray
            }
        }
    }

    var status: Status {
        if isAvailable {
            .installed
        } else if isUsed {
            .missing
        } else {
            .notUsed
        }
    }

    var displayName: String {
        switch name {
        case "ffmpeg": "FFmpeg"
        case "ffprobe": "FFprobe"
        default: name
        }
    }

    var statusTitle: String {
        switch status {
        case .installed: L10n.ServerTools.installed
        case .missing: L10n.ServerTools.missing
        case .notUsed: L10n.ServerTools.notUsed
        }
    }

    var statusStyle: Typography.TextStyle {
        status.textStyle
    }

    var installedVersion: String? {
        isAvailable ? version : nil
    }

    var detail: String? {
        detail(includingVersion: true)
    }

    func detail(includingVersion: Bool) -> String? {
        var parts: [String] = []
        if let installedVersion {
            if includingVersion { parts.append(installedVersion) }
        } else if status == .missing, let installPackage {
            parts.append(L10n.ServerTools.package(installPackage))
        }
        if !missingFormats.isEmpty {
            parts.append(L10n.ServerTools.missingFormats(missingFormats.joined(separator: ", ")))
        }
        return parts.isEmpty ? nil : parts.joined(separator: InspectorMetrics.separator)
    }
}

public struct ServerToolsView: View {
    let store: StoreOf<ServerToolsFeature>

    public init(store: StoreOf<ServerToolsFeature>) {
        self.store = store
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ServerSettingsMetrics.contentSpacing) {
                if store.isUnavailable {
                    AdminOnlyGuide(message: L10n.ServerTools.unavailable)
                } else if let message = store.phase.errorMessage {
                    EmptyGuide(title: L10n.Common.loadFailedTitle, isEmbedded: true) {
                        EmptyGuideTile(icon: IconKit.error, tone: .negative)
                    } detail: {
                        GuideBody(message)
                    } actions: {
                        GuideButton(L10n.Common.retry) { store.send(.onAppear) }
                    }
                } else if store.phase == .loaded {
                    toolsCard(store.tools)
                } else if store.phase == .loading {
                    toolsCard(ServerSettingsPlaceholder.tools).skeletonPage()
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, ServerSettingsMetrics.horizontalPadding)
            .padding(.vertical, ServerSettingsMetrics.contentSpacing)
        }
        .guideAlignment(isGuideShown: store.phase.errorMessage != nil)
        .backgroundGradient(bottomEdge: .faded)
        .navigationTitle(L10n.ServerTools.navigationTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !store.isUnavailable {
                ToolbarItem(placement: .topBarTrailing) {
                    InfoSheetButton(title: L10n.ServerTools.navigationTitle, message: L10n.ServerTools.subtitle)
                }
            }
        }
        .onAppear { store.send(.onAppear) }
    }

    private func toolsCard(_ tools: [ServerCapability]) -> some View {
        Card {
            VStack(alignment: .leading, spacing: .space12) {
                ForEach(tools) { tool in
                    if tool.id != tools.first?.id { Divider() }
                    ServerToolRow(tool: tool)
                }
            }
        }
    }
}

private struct ServerToolRow: View {
    let tool: ServerCapability

    var body: some View {
        HStack(alignment: .center, spacing: .space12) {
            VStack(alignment: .leading, spacing: .space4) {
                HStack(spacing: .space8) {
                    Text(tool.displayName).type(.body2(.semibold), style: .primaryOnSurface)
                    if let version = tool.installedVersion {
                        DSChip(text: version, tone: .gray)
                    }
                }
                if let detail = tool.detail(includingVersion: false) {
                    Text(detail).type(.body3(.regular), style: .secondary)
                }
            }
            Spacer(minLength: .space8)
            DSChip(text: tool.statusTitle, tone: tool.status.tone)
        }
        .padding(.vertical, .space8)
        .accessibilityElement(children: .combine)
    }
}

#Preview("Mixed") {
    NavigationStack {
        ServerToolsView(store: Store(initialState: {
            var state = ServerToolsFeature.State(serverURL: ServerSettingsPreview.serverURL)
            state.tools = [
                ServerCapability(name: "ffmpeg", isAvailable: true, version: "7.1", installPackage: "ffmpeg"),
                ServerCapability(name: "ripgrep", isAvailable: false, installPackage: "ripgrep"),
                ServerCapability(name: "rsync", isAvailable: false, isUsed: false, installPackage: "rsync"),
                ServerCapability(
                    name: "7-Zip", isAvailable: true, version: "24.08", installPackage: "7zip", missingFormats: ["rar"]
                ),
            ]
            state.phase = .loaded
            return state
        }()) { ServerToolsFeature() })
    }
}

#Preview("Failed") {
    NavigationStack {
        ServerToolsView(store: Store(initialState: {
            var state = ServerToolsFeature.State(serverURL: ServerSettingsPreview.serverURL)
            state.phase = .failed(SampleName.serverUnreachable)
            return state
        }()) { ServerToolsFeature() })
    }
}

#Preview("Loading") {
    NavigationStack {
        ServerToolsView(store: Store(initialState: {
            var state = ServerToolsFeature.State(serverURL: ServerSettingsPreview.serverURL)
            state.phase = .loading
            return state
        }()) { ServerToolsFeature() })
    }
}
