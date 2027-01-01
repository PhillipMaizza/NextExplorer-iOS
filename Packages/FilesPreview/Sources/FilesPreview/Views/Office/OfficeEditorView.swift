import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SampleData
import SwiftUI

public struct OfficeEditorView: View {
    let store: StoreOf<OfficeEditorFeature>
    var onShareLink: (() -> Void)?
    var onDownload: (() -> Void)?
    var onInfo: (() -> Void)?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.isRegularLayout) private var isRegularLayout

    public init(
        store: StoreOf<OfficeEditorFeature>,
        onShareLink: (() -> Void)? = nil,
        onDownload: (() -> Void)? = nil,
        onInfo: (() -> Void)? = nil
    ) {
        self.store = store
        self.onShareLink = onShareLink
        self.onDownload = onDownload
        self.onInfo = onInfo
    }

    public var body: some View {
        NavigationStack {
            content
                .backgroundGradient()
                .previewChrome(
                    title: store.item.name,
                    subtitle: store.statusSubtitle,
                    systemShare: .remote(store.item, serverURL: store.serverURL),
                    onShareLink: onShareLink,
                    onDownload: onDownload,
                    onInfo: onInfo,
                    hasFrostedBars: true,
                    hasBottomBar: false,
                    file: store.item,
                    onClose: { store.send(.closeButtonTapped) }
                )
        }
        .task { store.send(.task(colorScheme == .dark ? .dark : .light)) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                store.send(.backgrounded)
            }
        }
    }

    private var content: some View {
        ZStack {
            if let launch = store.launch {
                OfficeWebView(launch: launch) { store.send(.editor($0)) }
                    .ignoresSafeArea(edges: .bottom)
            } else if let message = store.phase.errorMessage {
                EmptyGuide(title: L10n.OfficeEditor.openFailedTitle, isEmbedded: !isRegularLayout) {
                    EmptyGuideTile(icon: IconKit.error, tone: .negative)
                } detail: {
                    GuideBody(message)
                    GuideButton(L10n.Common.retry) { store.send(.retryButtonTapped) }
                        .padding(.top, .space4)
                }
                .padding(.horizontal, .space16)
            } else {
                DSSpinner()
            }
            if store.isClosing {
                DSSpinner()
                    .accessibilityLabel(L10n.OfficeEditor.saving)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview("Loading") {
    OfficeEditorView(store: Store(initialState: OfficeEditorFeature.State(
        item: officePreviewItem,
        serverURL: officePreviewServer
    )) { OfficeEditorFeature() })
}

#Preview("Failed") {
    var state = OfficeEditorFeature.State(item: officePreviewItem, serverURL: officePreviewServer)
    state.phase = .failed(L10n.Error.offline)
    return OfficeEditorView(store: Store(initialState: state) { EmptyReducer() })
}

private let officePreviewItem = FileItem(
    name: "letter.docx",
    path: "Files/Documents",
    dateModified: .now,
    size: 4096,
    kind: "docx"
)

private let officePreviewServer = SampleServer.cloudURL
