import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesTextViewer
import FolderPickerFeature
import Localization
import NXTSwiftUI
import SwiftUI

/// What a restore asks and shows, on the trash list and inside a deleted folder alike: the share
/// link question, the folder picker for Restore To, its progress while it runs, and the result.
struct TrashRestorePrompts: ViewModifier {
    @Bindable var store: StoreOf<TrashRestoreFeature>
    /// The screen's own result, beside the restore's: one toast shows whichever changed last.
    let screenNotice: TrashNotice?
    var refreshFailure: TrashNotice?
    @State private var toast: DSToastMessage?

    func body(content: Content) -> some View {
        content
            .dsAlert(isPresented: shareChoiceBinding) { shareChoiceAlert }
            .sheet(item: $store.scope(state: \.destinationPicker, action: \.destinationPicker)) { pickerStore in
                DestinationPickerView(store: pickerStore)
            }
            .dsToast(shown: store.phase.progressToast { store.send(.cancelButtonTapped) })
            .dsToast($toast)
            .onChange(of: store.notice) { _, notice in show(notice) }
            .onChange(of: screenNotice) { _, notice in show(notice) }
            .onChange(of: refreshFailure) { _, notice in show(notice) }
    }

    private func show(_ notice: TrashNotice?) {
        guard let notice else { return }
        switch notice.kind {
        case .failure: toast = .notice(notice.title, reason: notice.reason, style: .failure)
        case .undoable, .undoablePartial:
            toast = .notice(
                notice.title,
                reason: notice.reason,
                style: notice.kind == .undoable ? .success : .warning,
                actionTitle: L10n.Menu.undo
            ) { store.send(.undoButtonTapped) }
        case .success: toast = .notice(notice.title, reason: notice.reason, style: .success)
        case .partial: toast = .notice(notice.title, reason: notice.reason, style: .warning)
        }
    }

    private var shareChoiceBinding: Binding<Bool> {
        .shown(store.awaiting?.shareChoice != nil)
    }

    private var shareChoiceAlert: DSAlertSheet {
        let request = store.awaiting?.shareChoice
        var lines = [L10n.Trash.sharesChooseMessage(request?.shareCount ?? 0)]
        if request?.destination != nil {
            lines.append(L10n.Trash.sharesChooseElsewhere)
        }
        return DSAlertSheet(
            icon: .shareLink,
            title: L10n.Trash.sharesChooseTitle,
            message: lines.joined(separator: "\n\n"),
            confirmTitle: L10n.Trash.sharesKeep,
            dismissTitle: L10n.Dialog.dontRestore,
            neutralTitle: L10n.Trash.sharesDrop,
            role: .reversible,
            onConfirm: { store.send(.shareChoiceMade(.restore)) },
            onNeutral: { store.send(.shareChoiceMade(.drop)) },
            onDismiss: { store.send(.shareChoiceDismissed) }
        )
    }
}

struct TrashTextSheet: View {
    let state: TrashTextPreview.State
    var subtitle: String?
    var onRestore: (() -> Void)?
    var onDeletePermanently: (() -> Void)?
    let onClose: () -> Void

    var body: some View {
        NavigationStack {
            Group {
                switch state {
                case let .loaded(_, text) where text.content.isEmpty:
                    EmptyStateView(icon: IconKit.document, message: L10n.Trash.emptyFile)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                case let .loaded(_, text):
                    CodeEditorView(
                        kind: TrashRowText.kind(text.name, isDirectory: false),
                        text: .constant(text.content),
                        isEditable: false
                    )
                    .padding(.top, .space16)
                case .loading, .closed:
                    DSSpinner()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .background(Color.backgroundPrimary)
            .navigationTitle(state.opened?.name ?? "")
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .principal) {
                        VStack(spacing: .zero) {
                            Text(state.opened?.name ?? "")
                                .type(.body2(.semibold), style: .primaryOnSurface)
                                .truncationMode(.middle)
                            if let subtitle {
                                Text(subtitle).type(.caption(.regular), style: .secondary)
                            }
                        }
                        .lineLimit(1)
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: .zero) {
                    if let onRestore {
                        DSSheetFooter {
                            TrashItemButtons(
                                onRestore: onRestore,
                                onRestoreTo: nil,
                                onDeletePermanently: onDeletePermanently
                            )
                        }
                        .dsBottomBarBackground()
                    }
                }
            #endif
                .toolbar {
                    DismissToolbarItem(L10n.Common.close, action: onClose)
                }
        }
    }
}

#Preview("Share link question") {
    Color.backgroundPrimary
        .modifier(TrashRestorePrompts(
            store: Store(initialState: {
                var state = TrashRestoreFeature.State(serverURL: TrashPreviewData.serverURL)
                state.awaiting = .shareChoice(.init(target: .items(["t1"]), destination: "Files", shareCount: 2))
                return state
            }()) { TrashRestoreFeature() },
            screenNotice: nil
        ))
}

#Preview("Restoring") {
    Color.backgroundPrimary
        .modifier(TrashRestorePrompts(
            store: Store(initialState: {
                var state = TrashRestoreFeature.State(serverURL: TrashPreviewData.serverURL)
                state.phase = .inPlace
                return state
            }()) { TrashRestoreFeature() },
            screenNotice: nil
        ))
}

#Preview("Restoring into a folder") {
    Color.backgroundPrimary
        .modifier(TrashRestorePrompts(
            store: Store(initialState: {
                var state = TrashRestoreFeature.State(serverURL: TrashPreviewData.serverURL)
                state.phase = .toFolder(progress: 0.4)
                return state
            }()) { TrashRestoreFeature() },
            screenNotice: nil
        ))
}

#Preview("Restoring into a folder, waiting, dark") {
    Color.backgroundPrimary
        .modifier(TrashRestorePrompts(
            store: Store(initialState: {
                var state = TrashRestoreFeature.State(serverURL: TrashPreviewData.serverURL)
                state.phase = .toFolder(progress: nil)
                return state
            }()) { TrashRestoreFeature() },
            screenNotice: nil
        ))
        .preferredColorScheme(.dark)
}

#Preview("Text file") {
    TrashTextSheet(
        state: .loaded(
            TrashTextPreview.Opened(itemID: "t1", path: "", name: SampleName.notesMarkdown),
            TrashText(name: SampleName.notesMarkdown, content: "# Notes\nKept for later.")
        ),
        onClose: {}
    )
}

#Preview("Text file loading, dark") {
    TrashTextSheet(
        state: .loading(TrashTextPreview.Opened(itemID: "t1", path: "", name: SampleName.notesMarkdown)),
        onClose: {}
    )
    .preferredColorScheme(.dark)
}
