#if os(iOS)
    import AppStorageKeys
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesClient
    import FilesSupport
    import Localization
    import SampleData
    import SwiftUI

    private enum Constants {
        static let backIconSize: CGFloat = .size16
    }

    private struct ArchiveEntryPreview: Identifiable, Equatable {
        let item: FileItem
        let fileURL: URL

        var id: String {
            fileURL.path
        }
    }

    public struct ArchiveEntryContent {
        public let item: FileItem
        public let fileURL: URL
        public let serverURL: URL
        public let text: ArchiveEntryText
        public let loadText: (Bool) async -> Void
        public let retryText: (Bool) -> Void
        public let resolveAsset: @MainActor (String) async -> URL?
        public let onDismiss: () -> Void
    }

    public struct ArchiveBrowserView<EntryPreview: View>: View {
        let onDismiss: () -> Void
        @ViewBuilder let entryPreview: (ArchiveEntryContent) -> EntryPreview

        @State private var store: StoreOf<ArchiveBrowserFeature>
        @State private var toastMessage: DSToastMessage?
        @AppStorage(AppStorageKeys.browseViewMode) private var viewModeRaw = FileListViewMode.list.rawValue

        private var item: FileItem {
            store.archive
        }

        private var serverURL: URL {
            store.serverURL
        }

        init(
            store: StoreOf<ArchiveBrowserFeature>,
            onDismiss: @escaping () -> Void,
            @ViewBuilder entryPreview: @escaping (ArchiveEntryContent) -> EntryPreview
        ) {
            self.onDismiss = onDismiss
            self.entryPreview = entryPreview
            _store = State(initialValue: store)
        }

        public init(
            item: FileItem,
            serverURL: URL,
            localFileURL: URL? = nil,
            onDismiss: @escaping () -> Void,
            @ViewBuilder entryPreview: @escaping (ArchiveEntryContent) -> EntryPreview
        ) {
            self.init(
                store: Store(
                    initialState: ArchiveBrowserFeature.State(
                        archive: item,
                        serverURL: serverURL,
                        localFileURL: localFileURL
                    )
                ) { ArchiveBrowserFeature() },
                onDismiss: onDismiss,
                entryPreview: entryPreview
            )
        }

        private var openedPreview: Binding<ArchiveEntryPreview?> {
            Binding(
                get: {
                    guard let entry = store.entry, case let .loaded(url) = entry.phase,
                          let file = store.files.first(where: { $0.path == entry.path }) else { return nil }
                    return ArchiveEntryPreview(item: file.fileItem, fileURL: url)
                },
                set: { preview in
                    if preview == nil, store.entry != nil {
                        store.send(.backButtonTapped)
                    }
                }
            )
        }

        public var body: some View {
            NavigationStack {
                content
                    .backgroundGradient()
                    .navigationTitle(store.path.last ?? item.name)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { toolbar }
            }
            .dsToast($toastMessage)
            .fullScreenCover(item: openedPreview) { preview in
                entryPreview(ArchiveEntryContent(
                    item: preview.item,
                    fileURL: preview.fileURL,
                    serverURL: serverURL,
                    text: store.entry?.text ?? .loading,
                    loadText: { rendersMarkdown in
                        await store.send(.textRequested(rendersMarkdown: rendersMarkdown)).finish()
                    },
                    retryText: { store.send(.textRetryButtonTapped(rendersMarkdown: $0)) },
                    resolveAsset: { relativePath in
                        await store.send(.assetRequested(relativePath)).finish()
                        return store.entry?.assets[relativePath]
                    },
                    onDismiss: { store.send(.backButtonTapped) }
                ))
            }
            .onChange(of: entryFailure) { _, failure in
                guard let failure else { return }
                toastMessage = .briefFailure(message: failure)
                store.send(.backButtonTapped)
            }
            .task { store.send(.task) }
            .onDisappear { store.send(.closed) }
        }

        private var entryFailure: String? {
            guard case let .failed(message)? = store.entry?.phase else { return nil }
            return message
        }

        @ToolbarContentBuilder
        private var toolbar: some ToolbarContent {
            ToolbarItem(placement: store.path.isEmpty ? .topBarLeading : .topBarTrailing) {
                Button { onDismiss() } label: {
                    IconKit.close.foregroundStyle(Color.primaryDS)
                }
                .accessibilityLabel(L10n.Common.close)
            }
            if !store.path.isEmpty {
                ToolbarItem(placement: .topBarLeading) {
                    Button { store.send(.backButtonTapped) } label: {
                        IconKit.back
                            .resizable()
                            .scaledToFit()
                            .foregroundStyle(Color.primaryDS)
                            .frame(width: Constants.backIconSize, height: Constants.backIconSize)
                    }
                    .accessibilityLabel(L10n.Common.back)
                }
            }
        }

        @ViewBuilder
        private var content: some View {
            if let failure = store.openingFailure {
                EmptyStateView(icon: IconKit.error, message: failure) {
                    store.send(.retryButtonTapped)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if store.phase != .loaded {
                DSSpinner()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if store.entries.isEmpty {
                EmptyGuide(title: L10n.Archive.emptyArchive) {
                    EmptyGuideTile(icon: IconKit.archiveDocument)
                } detail: {
                    EmptyView()
                }
            } else {
                switch FileListViewMode(rawValue: viewModeRaw) ?? .list {
                case .list: list
                case .grid: grid
                }
            }
        }

        private var list: some View {
            DSGroupedList {
                ForEach(store.entries) { entry in
                    openButton(entry) { ArchiveRow(entry: entry, isOpening: isOpening(entry)) }
                        .listRowBackground(Color.backgroundSecondary)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
        }

        private var grid: some View {
            ScrollView {
                FileGrid {
                    ForEach(store.entries) { entry in
                        openButton(entry) {
                            ArchiveTile(
                                entry: entry,
                                thumbnail: store.thumbnails[entry.path]?.image,
                                loadThumbnail: { await store.send(.thumbnailRequested(entry)).finish() },
                                isOpening: isOpening(entry)
                            )
                        }
                    }
                }
                .padding(FileGridMetrics.margin)
            }
        }

        private func isOpening(_ entry: ArchiveListingEntry) -> Bool {
            store.entry?.path == entry.path && store.entry?.phase == .loading
        }

        private func openButton(
            _ entry: ArchiveListingEntry,
            @ViewBuilder label: () -> some View
        ) -> some View {
            Button { store.send(.fileOpened(entry)) } label: { label() }
                .buttonStyle(DSPressableButtonStyle())
                .allowsHitTesting(store.entry?.phase != .loading)
        }
    }

    #Preview("Loading") {
        ArchiveBrowserView(
            item: FileItem(name: "bundle.zip", path: "", dateModified: Date(), size: 0, kind: "zip"),
            serverURL: SampleServer.url,
            onDismiss: {}
        ) { _ in EmptyView() }
    }
#endif
