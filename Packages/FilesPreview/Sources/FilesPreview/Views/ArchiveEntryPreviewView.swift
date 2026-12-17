#if os(iOS)
    import AppStorageKeys
    import CoreModels
    import DesignSystem
    import FilesArchive
    import FilesTextViewer
    import Localization
    import SwiftUI

    private enum Constants {
        static let statusSpacing: CGFloat = .space16
    }

    /// Preview for a file extracted from inside an archive: deliberately mirrors, rather than
    /// reuses, `BrowsePreviewRouter`'s branching: that one is wired to `BrowseFeature`'s
    /// store-driven fetch/save actions, which don't apply here (no server path to save back to,
    /// content already sits fully extracted on disk).
    struct ArchiveEntryPreviewView: View {
        let item: FileItem
        let fileURL: URL
        let serverURL: URL
        let text: ArchiveEntryText
        let loadText: (Bool) async -> Void
        let retryText: (Bool) -> Void
        let resolveAsset: @MainActor (String) async -> URL?
        let onDismiss: () -> Void

        var body: some View {
            if item.isUnsupportedForPreview {
                // Same Files-app style screen as the browse tab, minus the server actions: only
                // system-sharing the already-extracted file applies to an archive entry.
                UnsupportedFilePreviewView(item: item, systemShare: .local(fileURL), onDismiss: onDismiss)
            } else if item.isBrowsableArchive {
                // A nested .zip/.rar: browse the already-extracted local file in place, rather than
                // falling through to the text viewer and showing its raw bytes.
                ArchiveBrowserView(item: item, serverURL: serverURL, localFileURL: fileURL, onDismiss: onDismiss) {
                    ArchiveEntryPreviewView($0)
                }
            } else if item.isImage || item.isRawImage, !item.isSVG {
                ArchiveImagePreviewView(
                    fileName: item.name,
                    fileURL: fileURL,
                    isGIF: item.kind.lowercased() == "gif",
                    onDismiss: onDismiss
                )
            } else if item.isPreviewableViaDownload {
                FilePreviewContainerView(fileURL: fileURL, errorMessage: nil, onDismiss: onDismiss, file: item)
            } else if item.isStreamableMedia {
                // Local extracted file, so no auth cookie needed either way. `item.supportsThumbnail`
                // is always `false` for archive entries, so `StreamingPreviewView`'s poster never
                // renders. Non native containers/codecs play through libvlc via `VLCPlayerView`.
                if item.isNativelyPlayable {
                    StreamingPreviewView(item: item, url: fileURL, serverURL: serverURL, onDismiss: onDismiss)
                } else {
                    VLCPreviewView(item: item, url: fileURL, serverURL: serverURL, onDismiss: onDismiss)
                }
            } else {
                ArchiveTextEntryPreviewView(
                    item: item,
                    text: text,
                    loadText: loadText,
                    retryText: retryText,
                    resolveAsset: resolveAsset,
                    onDismiss: onDismiss
                )
            }
        }
    }

    extension ArchiveEntryPreviewView {
        init(_ content: ArchiveEntryContent) {
            self.init(
                item: content.item,
                fileURL: content.fileURL,
                serverURL: content.serverURL,
                text: content.text,
                loadText: content.loadText,
                retryText: content.retryText,
                resolveAsset: content.resolveAsset,
                onDismiss: content.onDismiss
            )
        }
    }

    private struct ArchiveImagePreviewView: View {
        let fileName: String
        let fileURL: URL
        let isGIF: Bool
        let onDismiss: () -> Void

        @State private var controls = GalleryChrome.Controls.shown

        var body: some View {
            iOSBody
        }

        private var iOSBody: some View {
            NavigationStack {
                imageContent
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture {
                        withAnimation(DSMotion.galleryFade) {
                            controls = controls.toggled
                        }
                    }
                    .navigationTitle(fileName)
                    .navigationBarTitleDisplayMode(.inline)
                    .navigationBarBackgroundHidden()
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button { onDismiss() } label: { IconKit.close.foregroundStyle(Color.primaryDS) }
                                .accessibilityLabel(L10n.Common.close)
                        }
                    }
                    .hidesNavigationBar(controls.isHidden)
                    .statusBarHidden(controls.isHidden)
            }
        }

        @ViewBuilder
        private var imageContent: some View {
            if isGIF {
                ZoomableScrollView { AnimatedImageView(fileURL: fileURL) }
            } else {
                AsyncImage(url: fileURL) { phase in
                    switch phase {
                    case let .success(image):
                        ZoomableScrollView { image.resizable().scaledToFit() }
                    case .failure:
                        VStack(spacing: Constants.statusSpacing) {
                            IconKit.warning
                                .resizable()
                                .scaledToFit()
                                .foregroundStyle(Color.negative)
                                .frame(width: .iconMedium, height: .iconMedium)
                            Text(L10n.Gallery.loadFailed).type(.body1(.regular), style: .secondary)
                        }
                    default:
                        DSSpinner()
                    }
                }
            }
        }
    }

    /// Read-only text/code viewer for an archive entry: no save action exists (there's nothing
    /// to save back into: the archive isn't re-written), so unlike `TextFilePreviewView` this has
    /// no edit toggle at all.
    private struct ArchiveTextEntryPreviewView: View {
        let item: FileItem
        let text: ArchiveEntryText
        let loadText: (Bool) async -> Void
        let retryText: (Bool) -> Void
        let resolveAsset: @MainActor (String) async -> URL?
        let onDismiss: () -> Void

        @Environment(\.screen) private var screen
        @AppStorage(AppStorageKeys.renderHTMLPages) private var shouldRenderHTMLPages = false
        @AppStorage(AppStorageKeys.renderMarkdownPages) private var shouldRenderMarkdownPages = false

        private var isMarkdown: Bool {
            FileItem.isMarkdown(kind: item.kind)
        }

        private var chrome: some View {
            NavigationStack {
                body_
                    .backgroundGradient()
                    .navigationTitle(item.name)
                    .navigationBarTitleDisplayMode(.inline)
                    .navigationBarBackgroundHidden()
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button { onDismiss() } label: { IconKit.close.foregroundStyle(Color.primaryDS) }
                                .accessibilityLabel(L10n.Common.close)
                        }
                    }
            }
        }

        var body: some View {
            chrome
                .task { await loadText(isMarkdown) }
        }

        @ViewBuilder
        private var body_: some View {
            switch text {
            case .failed where screen == .phone:
                GuideCard {
                    VStack(alignment: .leading, spacing: .space16) {
                        EmptyGuideTile(icon: IconKit.warning, tone: .negative)
                        Text(L10n.Archive.openFailed).type(.headline3, style: .primaryOnSurface)
                        Text(item.name).type(.body2(.regular), style: .secondary)
                        HStack(spacing: .space8) {
                            GuideButton(L10n.Common.retry) { retryText(isMarkdown) }
                            GuideButton(L10n.Common.close, role: .tertiary, action: onDismiss)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            case .failed:
                VStack(spacing: .space16) {
                    IconKit.warning
                        .resizable()
                        .scaledToFit()
                        .foregroundStyle(Color.negative)
                        .frame(width: .iconMedium, height: .iconMedium)
                    Text(L10n.Archive.openFailed).type(.body1(.regular), style: .secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            case let .loaded(content, renderedMarkdownHTML):
                if item.isHTML, shouldRenderHTMLPages {
                    HTMLRenderedView(cacheKey: item.id, html: content, resolveAsset: resolveAsset)
                } else if isMarkdown, shouldRenderMarkdownPages {
                    HTMLRenderedView(cacheKey: item.id, html: renderedMarkdownHTML, resolveAsset: resolveAsset)
                } else {
                    CodeEditorView(kind: item.kind, text: .constant(content), isEditable: false)
                }
            case .loading:
                DSSpinner().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private let previewNotes = FileItem(
        name: SampleName.notesText,
        path: SampleName.documents,
        dateModified: Date(),
        size: 1_200,
        kind: "txt"
    )

    #Preview("Text entry") {
        ArchiveEntryPreviewView(
            item: previewNotes,
            fileURL: URL(fileURLWithPath: "/"),
            serverURL: URL(fileURLWithPath: "/"),
            text: .loaded(text: "Meeting notes", markdownHTML: ""),
            loadText: { _ in },
            retryText: { _ in },
            resolveAsset: { _ in nil },
            onDismiss: {}
        )
    }

    #Preview("Failed entry") {
        ArchiveEntryPreviewView(
            item: previewNotes,
            fileURL: URL(fileURLWithPath: "/"),
            serverURL: URL(fileURLWithPath: "/"),
            text: .failed,
            loadText: { _ in },
            retryText: { _ in },
            resolveAsset: { _ in nil },
            onDismiss: {}
        )
    }
#endif
