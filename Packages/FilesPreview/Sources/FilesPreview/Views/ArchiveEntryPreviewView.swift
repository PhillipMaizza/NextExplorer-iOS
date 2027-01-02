#if os(iOS)
    import AppStorageKeys
    import CoreModels
    import DesignSystem
    import FilesArchive
    import FilesSupport
    import FilesTextViewer
    import Localization
    import SwiftUI

    private enum Constants {}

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
                    fileURL: fileURL,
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

    private struct ArchiveEntryShare: ToolbarContent {
        let fileURL: URL

        var body: some ToolbarContent {
            ToolbarItemGroup(placement: .bottomBar) {
                Spacer()
                SystemShareButton(source: .local(fileURL))
                Spacer()
            }
        }
    }

    private struct ArchiveEntryChrome: ViewModifier {
        let title: String
        let fileURL: URL
        let onDismiss: () -> Void
        @Environment(\.screen) private var screen
        @State private var finder: TextFinder?

        func body(content: Content) -> some View {
            if screen.usesPadDesign {
                content.previewChrome(title: title, systemShare: .local(fileURL), onClose: onDismiss)
            } else {
                content
                    .navigationTitle(title)
                    .navigationBarTitleDisplayMode(.inline)
                    .navigationBarBackgroundHidden()
                    .onTextFinderChange($finder)
                    .toolbar { ArchiveEntryShare(fileURL: fileURL) }
                    .toolbar { FindToolbarItem(finder: finder) }
                    .toolbar { DismissToolbarItem(L10n.Common.close, action: onDismiss) }
            }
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
                    .background(Color.black)
                    .modifier(ArchiveEntryChrome(title: fileName, fileURL: fileURL, onDismiss: onDismiss))
                    .hidesNavigationBar(controls.isHidden)
                    .hidesBottomBar(controls.isHidden)
                    .statusBarHidden(controls.isHidden)
            }
            .preferredColorScheme(.dark)
        }

        @ViewBuilder
        private var imageContent: some View {
            if isGIF {
                ZoomableScrollView { AnimatedImageView(fileURL: fileURL) }
                    .accessibilityLabel(fileName)
            } else {
                let fileURL = fileURL
                let maxPixelDimension = ImageGalleryPage.maxDecodePixelDimension
                GalleryFetchedPage(isNear: true, failureMessage: L10n.Gallery.loadFailed) {
                    let image = await Task.detached {
                        ImageDownsampling.image(
                            from: fileURL,
                            maxPixelDimension: maxPixelDimension
                        )
                    }.value
                    guard let image else { throw CocoaError(.fileReadCorruptFile) }
                    return image
                } content: { image in
                    ZoomableScrollView { Image(platformImage: image).resizable().scaledToFit() }
                        .accessibilityLabel(fileName)
                }
            }
        }
    }

    /// Read-only text/code viewer for an archive entry: no save action exists (there's nothing
    /// to save back into: the archive isn't re-written), so unlike `TextFilePreviewView` this has
    /// no edit toggle at all.
    private struct ArchiveTextEntryPreviewView: View {
        let item: FileItem
        let fileURL: URL
        let text: ArchiveEntryText
        let loadText: (Bool) async -> Void
        let retryText: (Bool) -> Void
        let resolveAsset: @MainActor (String) async -> URL?
        let onDismiss: () -> Void

        @AppStorage(AppStorageKeys.renderHTMLPages) private var shouldRenderHTMLPages = false
        @AppStorage(AppStorageKeys.renderMarkdownPages) private var shouldRenderMarkdownPages = false

        private var isMarkdown: Bool {
            FileItem.isMarkdown(kind: item.kind)
        }

        private var chrome: some View {
            NavigationStack {
                body_
                    .backgroundGradient()
                    .modifier(ArchiveEntryChrome(title: item.name, fileURL: fileURL, onDismiss: onDismiss))
            }
        }

        var body: some View {
            chrome
                .task { await loadText(isMarkdown) }
        }

        @ViewBuilder
        private var body_: some View {
            switch text {
            case .failed:
                EmptyStateView(icon: IconKit.error, message: L10n.Archive.openFailed) {
                    retryText(isMarkdown)
                }
                .padding(.horizontal, .space16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            case let .loaded(content, renderedMarkdownHTML):
                if item.isHTML, shouldRenderHTMLPages {
                    HTMLRenderedView(cacheKey: item.id, html: content, resolveAsset: resolveAsset)
                } else if isMarkdown, shouldRenderMarkdownPages {
                    HTMLRenderedView(cacheKey: item.id, html: renderedMarkdownHTML, resolveAsset: resolveAsset)
                } else {
                    CodeEditorView(kind: item.kind, text: .constant(content), isEditable: false)
                        .padding(.top, .space16)
                        .findsInText()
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
