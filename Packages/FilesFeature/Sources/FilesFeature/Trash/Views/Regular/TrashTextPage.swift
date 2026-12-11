import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Metrics {
    #if os(macOS)
        static let editorInset: CGFloat = .zero
    #else
        static let editorInset: CGFloat = PaneInset.card
    #endif
}

struct TrashTextPage: View {
    let state: TrashTextPreview.State
    let crumbs: [PathCrumb]
    let removal: String?
    let isBusy: Bool
    var onRestore: (() -> Void)?
    var onDelete: (() -> Void)?
    let onCrumbTapped: (PathCrumb) -> Void

    var body: some View {
        content
            .padding(Metrics.editorInset)
            .regularGroupedRows()
            .padding(.horizontal, PaneInset.sectionHeader)
            .padding(.bottom, PaneInset.card)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .backgroundGradient()
            .safeAreaInset(edge: .top, spacing: .zero) { header }
            .navigationTitle(state.opened?.name ?? "")
        #if os(macOS)
            .navigationBarBackButtonHidden()
        #else
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Color.clear
                        .frame(width: .zero, height: .zero)
                        .accessibilityHidden(true)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: .space8) { tools }
                        .labelStyle(.titleAndIcon)
                        .fixedSize()
                }
                .plainToolbarItem()
            }
        #endif
    }

    @ViewBuilder
    private var content: some View {
        if case let .loaded(opened, text) = state {
            CodeEditorView(
                kind: TrashRowText.kind(opened.name, isDirectory: false),
                text: .constant(text.content),
                isEditable: false
            )
        } else {
            DSSpinner()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var subtitle: String? {
        var parts = [removal].compactMap(\.self)
        if case let .loaded(_, text) = state {
            parts.append(FileSizeFormat.string(Int64(text.content.utf8.count)))
        }
        return parts.isEmpty ? nil : parts.joined(separator: InspectorMetrics.separator)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: .zero) {
            #if os(macOS)
                HStack(spacing: .space12) {
                    PaneCrumbs(crumbs: crumbs, onTap: onCrumbTapped)
                    Spacer(minLength: .space16)
                    tools
                }
                .padding(.horizontal, PaneInset.sectionHeader)
                .padding(.top, PaneInset.card)
            #endif
            PaneHeader(
                title: state.opened?.name ?? "",
                subtitle: subtitle,
                inset: PaneInset.sectionHeader,
                bottom: PaneInset.listGap
            )
        }
    }

    @ViewBuilder
    private var tools: some View {
        DSChip(text: L10n.AccessMode.readonly, tone: .gray)
        if let onRestore {
            Button(action: onRestore) {
                Label { Text(L10n.Trash.restore) } icon: { IconKit.restore }
            }
            .buttonStyle(.regularDS(.secondary))
            .disabled(isBusy)
        }
        if let onDelete {
            Button(role: .destructive, action: onDelete) {
                Label { Text(L10n.Trash.deletePermanently) } icon: { MenuIcon.delete.image }
            }
            .buttonStyle(.regularDS(.secondary))
            .disabled(isBusy)
        }
    }
}

#Preview("Text") {
    NavigationStack {
        TrashTextPage(
            state: .loaded(
                TrashTextPreview.Opened(itemID: "t1", path: "", name: SampleName.notesMarkdown),
                TrashText(name: SampleName.notesMarkdown, content: "# Notes\nKept for later.")
            ),
            crumbs: [PathCrumb(title: "Trash", path: "/")],
            removal: "Removed in 20 days",
            isBusy: false,
            onRestore: {},
            onDelete: {},
            onCrumbTapped: { _ in }
        )
        .paneContentInset()
    }
    .frame(width: 900, height: 600)
}

#Preview("Long name, narrow") {
    NavigationStack {
        TrashTextPage(
            state: .loaded(
                TrashTextPreview.Opened(itemID: "t2", path: "", name: "Dropped Upload from the shared link.txt"),
                TrashText(name: "Dropped Upload from the shared link.txt", content: "Uploaded through the link.")
            ),
            crumbs: [PathCrumb(title: "Trash", path: "/")],
            removal: "Removed in 20 days",
            isBusy: false,
            onRestore: {},
            onDelete: {},
            onCrumbTapped: { _ in }
        )
        .paneContentInset()
    }
    .frame(width: 520, height: 600)
}

#Preview("Loading, dark") {
    NavigationStack {
        TrashTextPage(
            state: .loading(TrashTextPreview.Opened(itemID: "t1", path: "Trips/plan.txt", name: "plan.txt")),
            crumbs: [PathCrumb(title: "Trash", path: "/"), PathCrumb(title: "Trips", path: "")],
            removal: nil,
            isBusy: false,
            onRestore: {},
            onCrumbTapped: { _ in }
        )
        .paneContentInset()
    }
    .frame(width: 900, height: 600)
    .preferredColorScheme(.dark)
}
