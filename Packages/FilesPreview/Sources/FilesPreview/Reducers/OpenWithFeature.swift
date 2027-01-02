#if os(macOS)
    import ComposableArchitecture
    import FilesClient
    import Foundation
    import Localization

    @Reducer
    public struct OpenWithFeature: Sendable {
        enum Phase: Equatable {
            case idle
            case working
            case failed

            var errorMessage: String? {
                switch self {
                case .failed: L10n.OpenWith.failed
                case .idle, .working: nil
                }
            }
        }

        @ObservableState
        public struct State: Equatable, Sendable {
            let source: SystemShareSource
            public let apps: MacOpenWithApps?
            var phase = Phase.idle
            var rawText: RawTextDocument?

            var isWorking: Bool {
                phase == .working
            }

            var errorMessage: String? {
                phase.errorMessage
            }

            var canViewAsText: Bool {
                source.fileName.map(MacRawTextSupport.applies(toFileNamed:)) ?? false
            }

            var printKind: PreviewPrintKind? {
                source.fileName.flatMap(PreviewPrintKind.init(fileName:))
            }
        }

        public enum Action: BindableAction, Sendable {
            case binding(BindingAction<State>)
            case openButtonTapped(MacOpenWithApp?)
            case viewAsTextButtonTapped
            case printButtonTapped
            case finished
            case textRead(RawTextDocument)
            case failed
        }

        var onFailure: (@MainActor @Sendable (String) -> Void)?

        @Dependency(\.filesClient) private var filesClient
        @Dependency(\.workspaceClient) private var workspace
        @Dependency(\.uuid) private var uuid

        public var body: some ReducerOf<Self> {
            BindingReducer()
            Reduce { state, action in
                switch action {
                case .binding:
                    return .none

                case let .openButtonTapped(app):
                    let name = state.source.fileName
                    return run(&state) { [workspace] url in
                        try await workspace.open(url, name ?? url.lastPathComponent, app?.url)
                        return .finished
                    }

                case .viewAsTextButtonTapped:
                    return run(&state) { [workspace, uuid] url in
                        let text = try await workspace.readText(url)
                        return .textRead(RawTextDocument(id: uuid(), name: url.lastPathComponent, text: text))
                    }

                case .printButtonTapped:
                    guard let kind = state.printKind else { return .none }
                    return run(&state) { [workspace] url in
                        try await workspace.print(url, kind)
                        return .finished
                    }

                case .finished:
                    state.phase = .idle
                    return .none

                case let .textRead(document):
                    state.phase = .idle
                    state.rawText = document
                    return .none

                case .failed:
                    state.phase = .failed
                    return .run { _ in await onFailure?(L10n.OpenWith.failed) }
                }
            }
        }

        private func run(
            _ state: inout State,
            _ work: @escaping @Sendable (URL) async throws -> Action
        ) -> Effect<Action> {
            guard state.phase != .working else { return .none }
            state.phase = .working
            let source = state.source
            return .run { [filesClient] send in
                do {
                    let url: URL = switch source {
                    case let .local(url?): url
                    case let .remote(item, serverURL): try await filesClient.downloadRawFile(serverURL, item)
                    case .local(nil), .unavailable: throw CocoaError(.fileNoSuchFile)
                    }
                    try await send(work(url))
                } catch {
                    guard !Task.isCancelled else { return }
                    await send(.failed)
                }
            }
        }
    }

    @MainActor
    public extension OpenWithFeature {
        static func store(
            source: SystemShareSource,
            onFailure: (@MainActor @Sendable (String) -> Void)? = nil
        ) -> StoreOf<OpenWithFeature> {
            @Dependency(\.workspaceClient) var workspace
            return Store(initialState: State(source: source, apps: source.fileName.map(workspace.apps))) {
                OpenWithFeature(onFailure: onFailure)
            }
        }
    }
#endif
