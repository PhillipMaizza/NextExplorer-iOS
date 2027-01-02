#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSupport
    import Localization
    import SampleData
    import SwiftUI

    public enum ArchivePeekExtract {
        case hidden
        case available(([String]?) -> Void)
        case needsServer(String)
    }

    public struct ArchivePeekCard<OpenWith: View>: View {
        let store: StoreOf<ArchiveBrowserFeature>
        let extract: ArchivePeekExtract
        @ViewBuilder let openWith: (ArchiveBrowserFeature.Source) -> OpenWith
        let onClose: () -> Void

        @FocusState private var focusedKey: String?

        public init(
            store: StoreOf<ArchiveBrowserFeature>,
            extract: ArchivePeekExtract,
            @ViewBuilder openWith: @escaping (ArchiveBrowserFeature.Source) -> OpenWith,
            onClose: @escaping () -> Void
        ) {
            self.store = store
            self.extract = extract
            self.openWith = openWith
            self.onClose = onClose
        }

        private var focusKey: String {
            store.entry?.path ?? store.path.joined(separator: "/")
        }

        private var openedFile: ArchiveListingEntry? {
            store.entry.flatMap { opened in store.files.first { $0.path == opened.path } }
        }

        public var body: some View {
            VStack(spacing: .zero) {
                header
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                footer
            }
            .macPeekCardChrome()
            .regularKeyFocus($focusedKey, equals: focusKey)
            .onAppear {
                focusedKey = focusKey
                store.send(.task)
            }
            .onChange(of: focusKey) { focusedKey = focusKey }
            .onKeyPress(.leftArrow) { step(-1) }
            .onKeyPress(.rightArrow) { step(1) }
            .onKeyPress(.upArrow) { moveHighlight(by: -MacPeekMetrics.columns) }
            .onKeyPress(.downArrow) { moveHighlight(by: MacPeekMetrics.columns) }
            .onKeyPress(.return) { openHighlight() }
            .onExitCommand(perform: onClose)
            .focusedSceneValue(
                \.archiveFolderBack,
                FocusedMenuAction(perform: goBack)
            )
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
            .accessibilityLabel(store.archive.name)
        }

        private var header: some View {
            HStack(spacing: .space12) {
                if store.isAtRoot {
                    ItemTile(kind: store.archive.kind, isDirectory: false, size: MacPeekMetrics.iconSize)
                } else {
                    DSIconButton(IconKit.back, label: L10n.Common.back) { store.send(.backButtonTapped) }
                }
                VStack(alignment: .leading, spacing: .space2) {
                    ArchivePeekCrumbs(names: store.crumbs, onTap: { store.send(.crumbButtonTapped($0)) })
                    Text(subtitle)
                        .type(.body3(.regular), style: .secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                extractControl
                DSIconButton(IconKit.regularClose, label: L10n.Common.close, action: onClose)
            }
            .padding(.leading, .space24)
            .padding(.trailing, .space16)
            .padding(.vertical, .space16)
        }

        @ViewBuilder
        private var extractControl: some View {
            if store.phase == .loaded {
                switch extract {
                case .hidden:
                    EmptyView()
                case let .available(onExtract):
                    if store.canExtract {
                        Button(L10n.Browse.actionExtract) { onExtract(store.extractPaths) }
                            .buttonStyle(.ds(.primary))
                    }
                case let .needsServer(version):
                    VStack(alignment: .trailing, spacing: .space4) {
                        Button(L10n.Browse.actionExtract) {}
                            .buttonStyle(.ds(.primary))
                            .disabled(true)
                        Text(L10n.Settings.serverNeeds(version))
                            .type(.caption(.regular), style: .secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }

        @ViewBuilder
        private var content: some View {
            if let message = store.phase.errorMessage {
                unreadable(message, retry: { store.send(.retryButtonTapped) })
            } else if store.phase != .loaded {
                DSSpinner()
            } else if let entry = store.entry, let openedFile {
                ArchivePeekStage(
                    file: openedFile,
                    phase: entry.phase,
                    files: store.files,
                    text: entry.text,
                    loadText: { await store.send(.textRequested(rendersMarkdown: false)).finish() },
                    openWith: openWith,
                    onRetry: openedFile.isEncrypted ? nil : { store.send(.retryButtonTapped) },
                    onStep: { store.send(.stepped($0)) },
                    onPick: { store.send(.fileOpened($0)) }
                )
            } else if store.entries.isEmpty, store.path.isEmpty {
                unreadable(L10n.Archive.unreadable)
            } else if store.entries.isEmpty {
                EmptyStateView(
                    icon: IconKit.folderFill,
                    message: L10n.Archive.emptyFolder
                )
            } else {
                ArchivePeekGrid(
                    entries: store.entries,
                    thumbnails: store.thumbnails,
                    highlightedPath: store.highlightedPath,
                    loadThumbnail: { await store.send(.thumbnailRequested($0)).finish() },
                    onOpen: { store.send(.fileOpened($0)) }
                )
            }
        }

        private func unreadable(_ message: String, retry: (() -> Void)? = nil) -> some View {
            FileSummaryView(item: store.archive, message: message) {
                HStack(spacing: .space8) {
                    if let retry {
                        Button(L10n.Common.retry, action: retry)
                            .buttonStyle(.ds(.primary))
                    }
                    openWith(store.source)
                }
                .fixedSize()
            }
        }

        private var footer: some View {
            HStack(spacing: .space16) {
                if store.phase == .loaded {
                    Text(L10n.Shared.itemCount(store.entries.count))
                        .type(.caption(.regular), style: .secondary)
                        .monospacedDigit()
                        .rollingNumber(store.entries.count)
                }
                Spacer(minLength: .zero)
                if store.entry != nil {
                    MacPeekHint(key: MacShortcutHint.sideArrows, title: L10n.Spotlight.hintMove)
                }
                if !store.isAtRoot {
                    MacPeekHint(key: MacShortcutHint.back, title: L10n.Common.back)
                }
                MacPeekHint(key: MacShortcutHint.escape, title: L10n.Common.close)
            }
            .padding(.horizontal, .space24)
            .padding(.vertical, .space12)
        }

        private var subtitle: String {
            if let openedFile, let index = store.openedIndex {
                return ArchivePeekText.detail(
                    openedFile,
                    position: L10n.PdfPreview.pageIndicator(index + 1, store.files.count)
                )
            }
            guard store.path.isEmpty else { return L10n.FileInfo.navigationTitleFolder }
            return [store.archive.kind.uppercased(), FileSizeFormat.string(store.archive.size)]
                .joined(separator: InspectorMetrics.separator)
        }

        private func goBack() {
            if store.isAtRoot {
                onClose()
            } else {
                store.send(.backButtonTapped)
            }
        }

        private func step(_ offset: Int) -> KeyPress.Result {
            guard store.entry != nil else { return moveHighlight(by: offset) }
            store.send(.stepped(offset))
            return .handled
        }

        private func moveHighlight(by offset: Int) -> KeyPress.Result {
            guard store.entry == nil, !store.entries.isEmpty else { return .ignored }
            store.send(.highlightMoved(by: offset))
            return .handled
        }

        private func openHighlight() -> KeyPress.Result {
            guard store.entry == nil, store.highlightedPath != nil else { return .ignored }
            store.send(.highlightOpened)
            return .handled
        }
    }

    @MainActor
    enum ArchivePeekText {
        static func detail(_ entry: ArchiveListingEntry, position: String? = nil) -> String {
            guard !entry.isDirectory else { return L10n.FileInfo.navigationTitleFolder }
            return ([entry.fileItem.previewTypeText, entry.size.map(FileSizeFormat.string), position]
                .compactMap(\.self))
                .joined(separator: InspectorMetrics.separator)
        }
    }

    struct ArchivePeekCrumbs: View {
        let names: [String]
        let onTap: (Int) -> Void

        var body: some View {
            HStack(spacing: .space4) {
                ForEach(Array(names.enumerated()), id: \.offset) { index, name in
                    if index > 0 {
                        IconKit.chevronRight
                            .font(.system(size: .size12))
                            .foregroundStyle(Color.secondaryDS)
                            .accessibilityHidden(true)
                    }
                    if index == names.count - 1 {
                        Text(name)
                            .type(.body2(.regular))
                            .lineLimit(1)
                            .truncationMode(.middle)
                    } else {
                        Button(name) { onTap(index) }
                            .buttonStyle(.plain)
                            .type(.body2(.regular), style: .secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
            }
        }
    }

    #Preview("Archive card") {
        ArchivePeekCard(
            store: Store(
                initialState: ArchiveBrowserFeature.State(
                    archive: FileItem(
                        name: "Brand Kit.zip",
                        path: "Files",
                        dateModified: .distantPast,
                        size: 10_200_000,
                        kind: "zip"
                    ),
                    serverURL: SampleServer.cloudURL
                )
            ) {
                ArchiveBrowserFeature()
            },
            extract: .available { _ in },
            openWith: { _ in EmptyView() },
            onClose: {}
        )
        .padding(MacPeekMetrics.margin)
        .frame(width: 960, height: 820)
        .background(Color.regularChrome)
    }

    #Preview("Archive card, server too old") {
        var state = ArchiveBrowserFeature.State(
            archive: FileItem(
                name: "logs.rar",
                path: "Files",
                dateModified: .distantPast,
                size: 3_100_000,
                kind: "rar"
            ),
            serverURL: SampleServer.cloudURL
        )
        state.phase = .loaded
        return ArchivePeekCard(
            store: Store(initialState: state) { EmptyReducer() },
            extract: .needsServer(ServerFeatureRequirement.archives.minimumVersion.description),
            openWith: { _ in EmptyView() },
            onClose: {}
        )
        .padding(MacPeekMetrics.margin)
        .frame(width: 960, height: 820)
        .background(Color.regularChrome)
    }

    #Preview("Unreadable archive") {
        var state = ArchiveBrowserFeature.State(
            archive: FileItem(name: "old.rar", path: "Files", dateModified: .distantPast, size: 7, kind: "rar"),
            serverURL: SampleServer.cloudURL
        )
        state.phase = .failed(L10n.Archive.unreadable)
        return ArchivePeekCard(
            store: Store(initialState: state) { EmptyReducer() },
            extract: .hidden,
            openWith: { _ in EmptyView() },
            onClose: {}
        )
        .padding(MacPeekMetrics.margin)
        .frame(width: 960, height: 820)
        .background(Color.regularChrome)
    }
#endif
