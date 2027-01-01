#if os(macOS)
    import CoreModels
    import DesignSystem
    import FilesSupport
    import Localization
    import SwiftUI

    struct MacPreviewBar<Trailing: View>: View {
        let title: String?
        var file: FileItem?
        var subtitle: String?
        let onClose: () -> Void
        @ViewBuilder var trailing: () -> Trailing

        var body: some View {
            HStack(spacing: .space12) {
                if let file {
                    FileTile(item: file, size: MacPeekMetrics.iconSize, shouldShowPlayBadge: false)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: .space2) {
                    if let title {
                        Text(title)
                            .type(.body2(.regular))
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    if let facts = subtitle ?? file?.macPeekFacts {
                        Text(facts)
                            .type(.body3(.regular), style: .secondary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: .space8) {
                    trailing()
                    DSIconButton(IconKit.regularClose, label: L10n.PreviewToolbar.close, action: onClose)
                        .keyboardShortcut(.cancelAction)
                }
            }
            .padding(.leading, .space24)
            .padding(.trailing, .space16)
            .padding(.vertical, .space16)
            .background(Color.regularCard)
        }
    }

    extension View {
        func macPreviewBar(
            title: String?,
            file: FileItem? = nil,
            onClose: @escaping () -> Void,
            @ViewBuilder trailing: @escaping () -> some View = { EmptyView() }
        ) -> some View {
            safeAreaInset(edge: .top, spacing: 0) {
                MacPreviewBar(title: title, file: file, onClose: onClose, trailing: trailing)
            }
        }
    }

    extension View {
        func macWorking(_ isWorking: Bool) -> some View {
            opacity(isWorking ? .zero : 1)
                .overlay {
                    if isWorking {
                        DSSpinner(size: .small)
                    }
                }
        }
    }

    #Preview("Name only") {
        Text(verbatim: SampleName.notesText)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .macPreviewBar(title: SampleName.notesText, onClose: {}) {
                Button(L10n.Common.edit) {}
                    .buttonStyle(.ds(.primary))
            }
            .previewCanvas(.dialog)
    }

    #Preview("File") {
        let file = FileItem(name: "Welcome.pdf", path: "", dateModified: Date(), size: 188_416, kind: "pdf")
        Text(verbatim: file.name)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .macPreviewBar(title: file.name, file: file, onClose: {}) {
                DSIconButton(IconKit.link, label: L10n.PreviewToolbar.createShareLink) {}
                DSIconButton(IconKit.ellipsis, label: L10n.Common.more) {}
            }
            .previewCanvas(.dialog)
    }
#endif
