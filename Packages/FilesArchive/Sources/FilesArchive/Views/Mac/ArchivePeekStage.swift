#if os(macOS)
    import CoreModels
    import DesignSystem
    import FilesSupport
    import FilesTextViewer
    import Localization
    import SwiftUI

    struct ArchivePeekStage<OpenWith: View>: View {
        let file: ArchiveListingEntry
        let phase: ArchiveBrowserFeature.OpenedEntry.Phase
        let files: [ArchiveListingEntry]
        var text = ArchiveEntryText.loading
        var loadText: () async -> Void = {}
        @ViewBuilder let openWith: (ArchiveBrowserFeature.Source) -> OpenWith
        var onRetry: (() -> Void)?
        let onStep: (Int) -> Void
        let onPick: (ArchiveListingEntry) -> Void

        private var index: Int {
            files.firstIndex(of: file) ?? .zero
        }

        var body: some View {
            VStack(spacing: .space16) {
                HStack(spacing: .space16) {
                    DSIconButton(IconKit.back, label: L10n.VersionedFiles.previous) { onStep(-1) }
                        .disabled(index == .zero)
                    content
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    DSIconButton(IconKit.chevronRight, label: L10n.VersionedFiles.next) { onStep(1) }
                        .disabled(index >= files.count - 1)
                }
                if files.count > 1 {
                    strip
                }
            }
            .padding(.space24)
            .background(Color.regularChrome)
        }

        @ViewBuilder
        private var content: some View {
            switch phase {
            case .loading:
                DSSpinner()
            case let .failed(message):
                FileSummaryView(item: file.fileItem, message: message) {
                    if let onRetry {
                        Button(L10n.Common.retry, action: onRetry)
                            .buttonStyle(.ds(.primary))
                    }
                }
            case let .loaded(url):
                ArchiveEntryBody(
                    item: file.fileItem,
                    fileURL: url,
                    text: text,
                    loadText: loadText,
                    openWith: openWith
                )
            }
        }

        private var strip: some View {
            ScrollViewReader { proxy in
                stripRow.onChange(of: file, initial: true) { proxy.scrollTo(file.id) }
            }
        }

        private var stripRow: some View {
            ScrollView(.horizontal) {
                LazyHStack(spacing: .space8) {
                    ForEach(files) { sibling in
                        Button {
                            onPick(sibling)
                        } label: {
                            ItemTile(kind: sibling.kind, isDirectory: false, size: MacPeekMetrics.iconSize)
                                .padding(.space4)
                                .overlay {
                                    RoundedRectangle(cornerRadius: .radiusSmall, style: .continuous)
                                        .strokeBorder(
                                            sibling == file ? Color.accent : .clear,
                                            lineWidth: .borderWidthFocused
                                        )
                                }
                                .opacity(sibling == file ? 1 : MacPeekMetrics.dimmedOpacity)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(sibling.name)
                        .accessibilityAddTraits(sibling == file ? .isSelected : [])
                    }
                }
                .padding(.horizontal, .space4)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .defaultScrollAnchor(.center, for: .alignment)
        }
    }

    struct ArchiveEntryBody<OpenWith: View>: View {
        let item: FileItem
        let fileURL: URL
        let text: ArchiveEntryText
        let loadText: () async -> Void
        @ViewBuilder let openWith: (ArchiveBrowserFeature.Source) -> OpenWith

        private var isText: Bool {
            PreviewKind(item) == .text && item.size <= PreviewKind.maxTextBytes
        }

        var body: some View {
            if item.isUnsupportedForPreview || item.isArchive {
                FileSummaryView(item: item, message: nil) {
                    openWith(.local(fileURL))
                        .fixedSize()
                }
            } else if isText {
                Group {
                    switch text {
                    case let .loaded(text, _):
                        CodeEditorView(kind: item.kind, text: .constant(text), isEditable: false)
                            .findsInText()
                            .background(
                                Color.regularCard,
                                in: RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
                            )
                    case .failed:
                        FileSummaryView(item: item, message: L10n.Archive.openFailed)
                    case .loading:
                        DSSpinner()
                    }
                }
                .task(id: fileURL) { await loadText() }
            } else {
                QuickLookPreview(url: fileURL)
                    .id(fileURL)
            }
        }
    }

    #Preview("Loading") {
        let file = ArchiveListingEntry(path: "cover.jpg", name: "cover.jpg", isDirectory: false, size: 820_000)
        ArchivePeekStage(
            file: file,
            phase: .loading,
            files: [file],
            openWith: { _ in EmptyView() },
            onStep: { _ in },
            onPick: { _ in }
        )
        .frame(width: MacPeekMetrics.previewWidth, height: MacPeekMetrics.previewHeight)
    }

    #Preview("Failed") {
        let file = ArchiveListingEntry(path: "Contract.pdf", name: "Contract.pdf", isDirectory: false, size: 640_000)
        let other = ArchiveListingEntry(path: "cover.jpg", name: "cover.jpg", isDirectory: false, size: 820_000)
        ArchivePeekStage(
            file: file,
            phase: .failed(L10n.Archive.entryEncrypted),
            files: [file, other],
            openWith: { _ in EmptyView() },
            onStep: { _ in },
            onPick: { _ in }
        )
        .frame(width: MacPeekMetrics.previewWidth, height: MacPeekMetrics.previewHeight)
    }

    #Preview("Archive entry") {
        let file = ArchiveListingEntry(path: "photos.zip", name: "photos.zip", isDirectory: false, size: 5_120)
        ArchivePeekStage(
            file: file,
            phase: .loaded(URL(fileURLWithPath: "/System/Library/CoreServices/SystemVersion.plist")),
            files: [file],
            openWith: { _ in EmptyView() },
            onStep: { _ in },
            onPick: { _ in }
        )
        .frame(width: MacPeekMetrics.previewWidth, height: MacPeekMetrics.previewHeight)
    }
#endif
