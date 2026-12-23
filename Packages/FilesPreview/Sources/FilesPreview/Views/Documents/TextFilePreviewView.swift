import CoreModels
import DesignSystem
import FilesClient
import Localization
import NXTSwiftUI
import SampleData
import SwiftUI

/// Full screen viewer/editor for plain text and code files: the only "edit docs" scope the
/// user confirmed. The real `/api/preview` endpoint only serves images/RAW/video/audio/PDF,
/// so these kinds never go through `FilesClient.previewFile`; content comes from
/// `GET /api/editor` as raw text and saves back via `PUT /api/editor` instead.
public struct TextFilePreviewView: View {
    public init(
        item: FileItem,
        serverURL: URL,
        fileName: String,
        kind: String,
        content: String?,
        load: TextLoadState,
        onSave: @escaping (String) -> Void,
        onRetry: @escaping () -> Void,
        onDownload: (() -> Void)? = nil,
        onDismiss: @escaping () -> Void,
        state: TextPreviewState,
        send: @escaping (TextPreviewAction) -> Void,
        shouldStartEditing: Bool = false,
        canEdit: Bool = true
    ) {
        self.item = item
        self.serverURL = serverURL
        self.fileName = fileName
        self.kind = kind
        self.content = content
        self.load = load
        self.onSave = onSave
        self.onRetry = onRetry
        self.onDownload = onDownload
        self.onDismiss = onDismiss
        self.state = state
        self.send = send
        self.shouldStartEditing = shouldStartEditing
        self.canEdit = canEdit
    }

    let item: FileItem
    let serverURL: URL
    let fileName: String
    let kind: String
    let content: String?
    let load: TextLoadState
    let onSave: (String) -> Void
    let onRetry: () -> Void
    let onDownload: (() -> Void)?
    let onDismiss: () -> Void
    let state: TextPreviewState
    let send: (TextPreviewAction) -> Void
    /// A file the user just created opens ready to type, once; any other file opens to read.
    var shouldStartEditing = false
    var canEdit = true

    @State private var mode = TextEditMode.reading

    private var errorMessage: String? {
        if case let .failed(message) = load {
            message
        } else {
            nil
        }
    }

    private var saveFailureMessage: String? {
        if case let .saveFailed(message) = load {
            message
        } else {
            nil
        }
    }

    private var isLoading: Bool {
        load == .loading
    }

    private var isSaving: Bool {
        load == .saving
    }

    private var isConfirmingClose: Binding<Bool> {
        .shown(state.closeFlow == .confirming, onDismiss: { send(.closeAlertDismissed) })
    }

    private var savedNotice: DSToastNotice? {
        #if os(iOS)
            state.notice == .saved ? DSToastNotice(L10n.TextPreview.saved, serial: 0) : nil
        #else
            nil
        #endif
    }

    @Environment(\.openURL) private var openURL

    private var isEditing: Bool {
        mode == .editing
    }

    /// While no draft exists the editor reads `content` directly, so a freshly mounted `CodeEditorView`
    /// gets the full document on its first `makeUIView`; an empty string swapped in a render later left
    /// Runestone's document half built and blank when content arrived after the editor mounted.
    private var currentText: String {
        state.draft ?? content ?? ""
    }

    private var hasUnsavedChanges: Bool {
        isEditing && state.draft != nil && state.draft != content
    }

    /// Close asks first when there are edits, like any document editor, instead of dropping them.
    private func requestClose() {
        if hasUnsavedChanges {
            send(.closeRequested)
        } else {
            onDismiss()
        }
    }

    private var editorText: Binding<String> {
        .forwarding(currentText, to: { send(.draftEdited($0)) })
    }

    private var isHTML: Bool {
        FileItem.isHTML(kind: kind)
    }

    public var body: some View {
        chrome
            .dsToast(savedNotice, onDismiss: { send(.noticeDismissed) })
            .dsAlert(isPresented: isConfirmingClose) {
                DSAlertSheet(
                    icon: .rename,
                    title: L10n.TextPreview.unsavedTitle(fileName),
                    message: L10n.TextPreview.unsavedMessage,
                    confirmTitle: L10n.Common.save,
                    neutralTitle: L10n.TextPreview.dontSave,
                    onConfirm: { send(.saveAndClose(currentText)) },
                    onNeutral: { send(.discardAndClose) },
                    onDismiss: { send(.closeCancelled) }
                )
            }
            .onAppear {
                if shouldStartEditing, canEdit {
                    mode = .editing
                }
            }
            .onChange(of: isSaving) { wasSaving, nowSaving in
                guard wasSaving, !nowSaving, errorMessage == nil, saveFailureMessage == nil else { return }
                mode = .reading
            }
        #if os(iOS)
            .interactiveDismissDisabled(hasUnsavedChanges)
        #endif
    }

    private var chrome: some View {
        #if os(macOS)
            // A Mac sheet has no navigation toolbar: Close, Edit and Save sit in the preview bar,
            // and ⌘S saves while editing, like any Mac editor.
            editorBody
                .background(Color.regularCard.ignoresSafeArea())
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
                        if saveFailureMessage != nil, let onDownload {
                            ToolbarItem(placement: .topBarTrailing) {
                                Menu {
                                    Button(L10n.Common.download, action: onDownload)
                                } label: {
                                    IconKit.moreOptions.foregroundStyle(Color.primaryDS)
                                }
                                .accessibilityLabel(L10n.Common.more)
                            }
                        }
                        if isHTML {
                            ToolbarItem(placement: .topBarTrailing) { openInBrowserButton }
                        }
                        ToolbarItem(placement: .topBarTrailing) { editToggleButton }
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
                    .buttonStyle(.ds(.primary))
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
            VStack(spacing: .space8) {
                if let saveFailureMessage {
                    DSNote(
                        L10n.TextPreview.saveFailedMessage,
                        kind: .error,
                        title: L10n.TextPreview.saveFailedTitle,
                        actionTitle: L10n.Common.retry,
                        action: { onSave(currentText) }
                    )
                    .padding(.horizontal, .space16)
                    .accessibilityHint(saveFailureMessage)
                }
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
}

#Preview("Loading") {
    TextFilePreviewView(
        item: FileItem(name: SampleName.notesText, path: "", dateModified: Date(), size: 0, kind: "txt"),
        serverURL: SampleServer.url,
        fileName: SampleName.notesText,
        kind: "txt",
        content: nil,
        load: .loading,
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
        serverURL: SampleServer.url,
        fileName: SampleName.readme,
        kind: "md",
        content: "# NextExplorer\n\nA native iOS client for NextExplorer.",
        load: .idle,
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
        serverURL: SampleServer.url,
        fileName: "config.json",
        kind: "json",
        content: "{\n  \"key\": \"value\"\n}",
        load: .saving,
        onSave: { _ in },
        onRetry: {},
        onDismiss: {},
        state: TextPreviewState(),
        send: { _ in }
    )
}

#Preview("Save failed") {
    TextFilePreviewView(
        item: FileItem(name: SampleName.notesText, path: "", dateModified: Date(), size: 0, kind: "txt"),
        serverURL: SampleServer.url,
        fileName: SampleName.notesText,
        kind: "txt",
        content: "Draft text",
        load: .saveFailed(L10n.Common.saveFailed),
        onSave: { _ in },
        onRetry: {},
        onDownload: {},
        onDismiss: {},
        state: TextPreviewState(),
        send: { _ in }
    )
}

#Preview("Error") {
    TextFilePreviewView(
        item: FileItem(name: SampleName.notesText, path: "", dateModified: Date(), size: 0, kind: "txt"),
        serverURL: SampleServer.url,
        fileName: SampleName.notesText,
        kind: "txt",
        content: nil,
        load: .failed(L10n.TextPreview.loadFailed),
        onSave: { _ in },
        onRetry: {},
        onDismiss: {},
        state: TextPreviewState(),
        send: { _ in }
    )
}

public enum TextLoadState: Equatable {
    case idle
    case loading
    case saving
    case saveFailed(String)
    case failed(String)
}
