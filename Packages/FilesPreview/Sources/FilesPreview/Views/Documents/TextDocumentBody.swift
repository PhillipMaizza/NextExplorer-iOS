import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import FilesTextViewer
import SampleData
import SwiftUI

/// A text file's content: rendered as a page for HTML and Markdown when Settings asks for it and
/// the file is not being edited, otherwise syntax highlighted code. Shared by the editor and the
/// gallery's read only text page.
struct TextDocumentBody: View {
    let item: FileItem
    let serverURL: URL
    let kind: String
    /// The text as loaded; the Markdown render follows it.
    let content: String?
    /// What the code view shows and, while editing, writes.
    @Binding var text: String
    var isEditing = false
    /// Room for bars floating over the page: the text starts below them and scrolls under.
    var contentInsets = EdgeInsets()
    /// A tap while reading, for the gallery to show and hide its bars.
    var onTap: (() -> Void)?
    var onEscape: (() -> Void)?

    @State private var store = Store(initialState: TextDocumentFeature.State()) { TextDocumentFeature() }
    @AppStorage(AppStorageKeys.renderHTMLPages) private var shouldRenderHTMLPages = false
    @AppStorage(AppStorageKeys.renderMarkdownPages) private var shouldRenderMarkdownPages = false
    @Dependency(\.filesClient) private var filesClient
    #if os(iOS)
        @Environment(\.screen) private var screen
    #endif

    private var isHTML: Bool {
        FileItem.isHTML(kind: kind)
    }

    private var isMarkdown: Bool {
        FileItem.isMarkdown(kind: kind)
    }

    var body: some View {
        document
            .task(id: content) {
                await store.send(.markdownRequested(content: content, isMarkdown: isMarkdown)).finish()
            }
    }

    @ViewBuilder
    private var document: some View {
        if !isEditing, isHTML && shouldRenderHTMLPages || isMarkdown && shouldRenderMarkdownPages {
            // Editing always drops back to code: there's no in place editor for a rendered page.
            renderedPage
        } else if showsPageBesideText {
            HStack(spacing: .zero) {
                code.findsInText()
                Hairline(.vertical)
                renderedPage
            }
        } else {
            code.findsInText()
        }
    }

    private var showsPageBesideText: Bool {
        #if os(iOS)
            screen.usesPadDesign && (isHTML || isMarkdown)
        #else
            false
        #endif
    }

    private var renderedPage: some View {
        HTMLRenderedView(
            cacheKey: item.id,
            html: isHTML ? content ?? text : store.renderedMarkdownHTML,
            resolveAsset: resolveServerAsset
        )
        .padding(.top, contentInsets.top)
        .padding(.bottom, contentInsets.bottom)
    }

    @ViewBuilder
    private var code: some View {
        // Tree sitter highlighting (Runestone) whether or not editing: it helps reading as much
        // as writing.
        #if os(macOS)
            if !isEditing, let pretty = store.pretty, pretty.source == text {
                CodeEditorView(kind: kind, text: .constant(pretty.text), isEditable: false, onEscape: onEscape)
            } else {
                CodeEditorView(kind: kind, text: $text, isEditable: isEditing, onEscape: onEscape)
                    .task(id: isEditing ? nil : text) {
                        guard !isEditing else { return }
                        await store.send(.prettyPrintRequested(text: text, kind: kind)).finish()
                    }
            }
        #else
            CodeEditorView(
                kind: kind,
                text: $text,
                isEditable: isEditing,
                contentInsets: UIEdgeInsets(
                    top: contentInsets.top + .space16,
                    left: 0,
                    bottom: contentInsets.bottom,
                    right: 0
                ),
                onTap: onTap
            )
            .gesture(TapGesture(), including: onTap == nil ? .subviews : .all)
        #endif
    }

    /// Downloads a same folder asset (`downloadRawFile` has no extension restriction, unlike
    /// `previewFile`'s `GET /api/preview`) for both the HTML and the Markdown page.
    private func resolveServerAsset(relativePath: String) async -> URL? {
        guard let resolved = RelativeAssetPath.resolve(relativePath, relativeTo: item.path) else { return nil }
        let sibling = FileItem(
            name: resolved.name,
            path: resolved.parent,
            dateModified: Date(timeIntervalSince1970: 0),
            size: 0,
            kind: (resolved.name as NSString).pathExtension
        )
        return try? await filesClient.downloadRawFile(serverURL, sibling)
    }
}

#Preview("Code") {
    TextDocumentBody(
        item: FileItem(name: "config.json", path: "", dateModified: .distantPast, size: 24, kind: "json"),
        serverURL: SampleServer.url,
        kind: "json",
        content: "{\n  \"key\": \"value\"\n}",
        text: .constant("{\n  \"key\": \"value\"\n}")
    )
}

#Preview("Editing") {
    TextDocumentBody(
        item: FileItem(name: SampleName.notesText, path: "", dateModified: .distantPast, size: 5, kind: "txt"),
        serverURL: SampleServer.url,
        kind: "txt",
        content: "Hello",
        text: .constant("Hello, edited"),
        isEditing: true
    )
}

#Preview("Empty") {
    TextDocumentBody(
        item: FileItem(name: "empty.md", path: "", dateModified: .distantPast, size: 0, kind: "md"),
        serverURL: SampleServer.url,
        kind: "md",
        content: "",
        text: .constant("")
    )
}
