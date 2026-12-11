#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesClient
    import FolderPickerFeature
    import Localization
    import SwiftUI

    private enum Constants {
        static let backIconSize: CGFloat = .iconSmall
    }

    private struct ArchiveEntryPreview: Identifiable, Equatable {
        let item: FileItem
        let fileURL: URL

        var id: String {
            fileURL.path
        }
    }

    struct ArchiveBrowserView: View {
        let onDismiss: () -> Void

        @State private var store: StoreOf<ArchiveBrowserFeature>
        @State private var toastMessage: DSToastMessage?

        private var item: FileItem {
            store.archive
        }

        private var serverURL: URL {
            store.serverURL
        }

        init(store: StoreOf<ArchiveBrowserFeature>, onDismiss: @escaping () -> Void) {
            self.onDismiss = onDismiss
            _store = State(initialValue: store)
        }

        init(item: FileItem, serverURL: URL, localFileURL: URL? = nil, onDismiss: @escaping () -> Void) {
            self.init(
                store: Store(
                    initialState: ArchiveBrowserFeature.State(
                        archive: item,
                        serverURL: serverURL,
                        localFileURL: localFileURL
                    )
                ) { ArchiveBrowserFeature() },
                onDismiss: onDismiss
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
                        store.send(.backTapped)
                    }
                }
            )
        }

        var body: some View {
            NavigationStack {
                content
                    .backgroundGradient()
                    .navigationTitle(store.path.last ?? item.name)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { toolbar }
            }
            .dsToast($toastMessage)
            .fullScreenCover(item: openedPreview) { preview in
                ArchiveEntryPreviewView(
                    item: preview.item,
                    fileURL: preview.fileURL,
                    serverURL: serverURL,
                    text: store.entry?.text ?? .loading,
                    loadText: { rendersMarkdown in
                        await store.send(.textRequested(rendersMarkdown: rendersMarkdown)).finish()
                    },
                    resolveAsset: { relativePath in
                        await ArchiveBrowserFeature.resolveAsset(
                            relativePath,
                            relativeTo: preview.item.path,
                            in: item,
                            serverURL: serverURL,
                            source: store.source
                        )
                    },
                    onDismiss: { store.send(.backTapped) }
                )
            }
            .onChange(of: entryFailure) { _, failure in
                guard let failure else { return }
                toastMessage = DSToastMessage(icon: IconKit.errorFill, text: failure)
                store.send(.backTapped)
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
            if !store.path.isEmpty {
                ToolbarItem(placement: .topBarLeading) {
                    Button { store.send(.backTapped) } label: {
                        IconKit.back
                            .resizable()
                            .scaledToFit()
                            .foregroundStyle(Color.primaryDS)
                            .frame(width: Constants.backIconSize, height: Constants.backIconSize)
                    }
                    .accessibilityLabel(L10n.Common.back)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { onDismiss() } label: {
                    IconKit.close.foregroundStyle(Color.primaryDS)
                }
                .accessibilityLabel(L10n.Common.close)
            }
        }

        @ViewBuilder
        private var content: some View {
            if let failure = store.phase.errorMessage {
                EmptyStateView(icon: IconKit.warning, message: failure) { store.send(.retryTapped) }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if store.phase != .loaded {
                DSSpinner()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if store.entries.isEmpty {
                EmptyGuide(title: L10n.Archive.emptyArchive) {
                    EmptyGuideTile(icon: IconKit.archiveDocument)
                } detail: {
                    Button(L10n.Common.close) { onDismiss() }
                        .buttonStyle(.regularDS(.secondary))
                        .padding(.top, .space8)
                }
            } else {
                ScrollView {
                    FileGrid {
                        ForEach(store.entries) { entry in
                            Button {
                                store.send(.fileOpened(entry))
                            } label: {
                                ArchiveTile(
                                    entry: entry,
                                    thumbnail: store.thumbnails[entry.path]?.image,
                                    loadThumbnail: { await store.send(.thumbnailRequested(entry)).finish() },
                                    isOpening: store.entry?.path == entry.path && store.entry?.phase == .loading
                                )
                            }
                            .buttonStyle(DSPressableButtonStyle())
                            .disabled(store.entry?.phase == .loading)
                        }
                    }
                    .padding(FileGridMetrics.margin)
                }
            }
        }
    }

    #Preview("Loading") {
        ArchiveBrowserView(
            item: FileItem(name: "bundle.zip", path: "", dateModified: Date(), size: 0, kind: "zip"),
            serverURL: SampleServer.url,
            onDismiss: {}
        )
    }
#endif
