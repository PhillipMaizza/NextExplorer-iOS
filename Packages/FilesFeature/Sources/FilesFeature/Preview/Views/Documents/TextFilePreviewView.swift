import CoreModels
import DesignSystem
import FilesClient
import Localization
import SwiftUI

/// Full screen viewer/editor for plain text and code files: the only "edit docs" scope the
/// user confirmed. The real `/api/preview` endpoint only serves images/RAW/video/audio/PDF,
/// so these kinds never go through `FilesClient.previewFile`; content comes from
/// `GET /api/editor` as raw text and saves back via `PUT /api/editor` instead.
struct TextFilePreviewView: View {
    let item: FileItem
    let serverURL: URL
    let fileName: String
    let kind: String
    let content: String?
    let errorMessage: String?
    let isLoading: Bool
    let isSaving: Bool
    let onSave: (String) -> Void
    let onRetry: () -> Void
    let onDismiss: () -> Void
    let state: TextPreviewState
    let send: (TextPreviewAction) -> Void
    /// A file the user just created opens ready to type, once; any other file opens to read.
    var shouldStartEditing = false
    var canEdit = true

    /// The edit buffer, `nil` until the user first types. While `nil`, the editor reads `content`
    /// directly, so a freshly mounted `CodeEditorView` gets the full document on its very first
    /// `makeUIView` instead of an empty string that a lagged `draft` copy would swap in one render
    /// later. That empty then swap is what left Runestone's document half built and blank when the
    /// content arrived after the editor mounted (a slow "Everywhere" search hit this every time).
    @State private var draft: String?
    @State private var mode = TextEditMode.reading

    private var isConfirmingClose: Binding<Bool> {
        Binding(get: { state.closeFlow == .confirming }, set: { isShown in
            if !isShown, state.closeFlow == .confirming {
                send(.closeCancelled)
            }
        })
    }

    private var savedToast: Binding<DSToastMessage?> {
        Binding(
            get: {
                #if os(iOS)
                    state.notice == .saved ? .success(L10n.TextPreview.saved) : nil
                #else
                    nil
                #endif
            },
            set: {
                if $0 == nil {
                    send(.noticeDismissed)
                }
            }
        )
    }

    @Environment(\.openURL) private var openURL

    /// The text currently shown/edited: the edit buffer once the user has typed, otherwise the
    /// loaded `content` verbatim.
    private var isEditing: Bool {
        mode == .editing
    }

    private var currentText: String {
        draft ?? content ?? ""
    }

    private var hasUnsavedChanges: Bool {
        isEditing && draft != nil && draft != content
    }

    /// Close asks first when there are edits, like any document editor, instead of dropping them.
    private func requestClose() {
        if hasUnsavedChanges {
            send(.closeRequested)
        } else {
            onDismiss()
        }
    }

    /// Editor binding: reads `currentText` (so the first render already has the full document),
    /// writes land in `draft`.
    private var editorText: Binding<String> {
        Binding(get: { currentText }, set: { draft = $0 })
    }

    private var isHTML: Bool {
        FileItem.isHTML(kind: kind)
    }

    var body: some View {
        chrome
            .dsToast(savedToast)
            .dsAlert(isPresented: isConfirmingClose) {
                DSAlertSheet(
                    icon: .rename,
                    title: L10n.TextPreview.unsavedTitle(fileName),
                    message: L10n.TextPreview.unsavedMessage,
                    confirmTitle: L10n.Common.save,
                    dismissTitle: L10n.Common.cancel,
                    neutralTitle: L10n.TextPreview.dontSave,
                    closeAccessibilityLabel: L10n.Common.close,
                    onConfirm: { send(.saveAndClose(currentText)) },
                    onNeutral: { send(.discardAndClose) },
                    onDismiss: { send(.closeCancelled) }
                )
            }
            // A new document (first load, or the reload after a save) discards any stale edit buffer so
            // the editor follows the authoritative `content` again.
            .onChange(of: content) { _, _ in draft = nil }
            .onAppear {
                if shouldStartEditing, canEdit {
                    mode = .editing
                }
            }
            .onChange(of: isSaving) { wasSaving, nowSaving in
                guard wasSaving, !nowSaving, errorMessage == nil else { return }
                mode = .reading
            }
    }

    private var chrome: some View {
        #if os(macOS)
            // A Mac sheet has no navigation toolbar: Close, Edit and Save sit in the preview bar,
            // and ⌘S saves while editing, like any Mac editor.
            editorBody
                .background(Color.macCard.ignoresSafeArea())
                .macPreviewBar(title: fileName, file: item, onClose: requestClose) {
                    macEditButton
                    macMoreButton
                }
        #else
            NavigationStack {
                editorBody
                    .background(Color.backgroundPrimary.ignoresSafeArea())
                    .navigationTitle(fileName)
                    .navigationBarTitleDisplayMode(.inline)
                    .navigationBarBackgroundHidden()
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) { editToggleButton }
                        if isHTML {
                            ToolbarItem(placement: .topBarTrailing) { openInBrowserButton }
                        }
                        ToolbarItem(placement: .topBarLeading) {
                            Button { requestClose() } label: { IconKit.close.foregroundStyle(Color.primaryDS) }
                                .accessibilityLabel(L10n.Common.close)
                        }
                    }
            }
        #endif
    }

    #if os(macOS)
        @ViewBuilder
        private var macEditButton: some View {
            if isSaving {
                DSSpinner(size: .small)
            } else if content != nil, canEdit {
                Button(mode.actionTitle, action: toggleEditing)
                    .buttonStyle(.macDS(.primary))
                    .keyboardShortcut(mode.shortcut)
            }
        }

        @ViewBuilder
        private var macMoreButton: some View {
            if isHTML, let url = FilesClient.rawFileURL(serverURL: serverURL, item: item) {
                DSIconButton(IconKit.web, label: L10n.Browse.actionOpenInBrowser) { openURL(url) }
            }
        }
    #else
        /// Leading nav bar item: toggles the Runestone editor between read only and editable; the
        /// checkmark state saves on tap. Hidden until there's content to edit.
        @ViewBuilder
        private var editToggleButton: some View {
            if isSaving {
                DSSpinner()
            } else if content != nil, canEdit {
                Button(action: toggleEditing) {
                    mode.actionIcon
                        .foregroundStyle(Color.primaryDS)
                }
                .accessibilityLabelWithTooltip(mode.actionTitle)
            }
        }

        /// Trailing nav bar item for `.html` files: hands the file's `/api/raw` URL to Safari.
        /// The server has no rendered HTML endpoint, so Safari shows the source (and a login page
        /// first if the server requires auth).
        @ViewBuilder
        private var openInBrowserButton: some View {
            if let url = FilesClient.rawFileURL(serverURL: serverURL, item: item) {
                Button {
                    openURL(url)
                } label: {
                    IconKit.web.foregroundStyle(Color.primaryDS)
                }
                .accessibilityLabelWithTooltip(L10n.Browse.actionOpenInBrowser)
            }
        }
    #endif

    private func toggleEditing() {
        // Saving updates `content` upstream, which refires the markdown render task above.
        if isEditing {
            onSave(currentText)
        }
        mode = mode.toggled
    }

    @ViewBuilder
    private var editorBody: some View {
        if let errorMessage {
            PreviewErrorView(message: errorMessage, onRetry: onRetry)
        } else if isLoading {
            DSSpinner()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            TextDocumentBody(
                item: item,
                serverURL: serverURL,
                kind: kind,
                content: content,
                text: editorText,
                isEditing: isEditing,
                onEscape: requestClose
            )
        }
    }
}

#Preview("Loading") {
    TextFilePreviewView(
        item: FileItem(name: SampleName.notesText, path: "", dateModified: Date(), size: 0, kind: "txt"),
        serverURL: URL(string: "https://nextexplorer.example.com") ?? URL(fileURLWithPath: "/"),
        fileName: SampleName.notesText,
        kind: "txt",
        content: nil,
        errorMessage: nil,
        isLoading: true,
        isSaving: false,
        onSave: { _ in },
        onRetry: {},
        onDismiss: {},
        state: TextPreviewState(),
        send: { _ in }
    )
}

#Preview("Reading") {
    TextFilePreviewView(
        item: FileItem(name: SampleName.readme, path: "", dateModified: Date(), size: 0, kind: "md"),
        serverURL: URL(string: "https://nextexplorer.example.com") ?? URL(fileURLWithPath: "/"),
        fileName: SampleName.readme,
        kind: "md",
        content: "# NextExplorer\n\nA native iOS client for NextExplorer.",
        errorMessage: nil,
        isLoading: false,
        isSaving: false,
        onSave: { _ in },
        onRetry: {},
        onDismiss: {},
        state: TextPreviewState(),
        send: { _ in }
    )
}

#Preview("Saving") {
    TextFilePreviewView(
        item: FileItem(name: "config.json", path: "", dateModified: Date(), size: 0, kind: "json"),
        serverURL: URL(string: "https://nextexplorer.example.com") ?? URL(fileURLWithPath: "/"),
        fileName: "config.json",
        kind: "json",
        content: "{\n  \"key\": \"value\"\n}",
        errorMessage: nil,
        isLoading: false,
        isSaving: true,
        onSave: { _ in },
        onRetry: {},
        onDismiss: {},
        state: TextPreviewState(),
        send: { _ in }
    )
}

#Preview("Error") {
    TextFilePreviewView(
        item: FileItem(name: SampleName.notesText, path: "", dateModified: Date(), size: 0, kind: "txt"),
        serverURL: URL(string: "https://nextexplorer.example.com") ?? URL(fileURLWithPath: "/"),
        fileName: SampleName.notesText,
        kind: "txt",
        content: nil,
        errorMessage: L10n.TextPreview.loadFailed,
        isLoading: false,
        isSaving: false,
        onSave: { _ in },
        onRetry: {},
        onDismiss: {},
        state: TextPreviewState(),
        send: { _ in }
    )
}
