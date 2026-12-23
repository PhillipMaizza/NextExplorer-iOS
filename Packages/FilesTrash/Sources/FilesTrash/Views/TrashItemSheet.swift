#if os(iOS)
    import CoreModels
    import DesignSystem
    import FilesSupport
    import Localization
    import SwiftUI

    struct TrashItemButtons: View {
        let onRestore: (() -> Void)?
        let onRestoreTo: (() -> Void)?
        let onDeletePermanently: (() -> Void)?

        var body: some View {
            VStack(spacing: .space12) {
                if let onRestore {
                    Button(L10n.Trash.restore, action: onRestore)
                        .buttonStyle(.ds(.primary, width: .full))
                }
                if let onRestoreTo {
                    Button(L10n.Trash.restoreToFolder, action: onRestoreTo)
                        .buttonStyle(.ds(.secondary, width: .full))
                }
                if let onDeletePermanently {
                    Button(L10n.Trash.deletePermanently, role: .destructive, action: onDeletePermanently)
                        .buttonStyle(.ds(.secondary, width: .full))
                }
            }
        }
    }

    struct TrashItemSheet: View {
        let item: TrashItem
        let now: Date
        let calendar: Calendar
        let onAction: (TrashFeature.TrashItemAction) -> Void
        let onClose: () -> Void

        private var facts: [(label: String, value: String)] {
            [
                (L10n.Trash.columnOriginalLocation, TrashRowText.location(item)),
                (L10n.Trash.columnDeletedBy, TrashRowText.deletedBy(item)),
                (L10n.Trash.columnDeletedOn, TrashRowText.deletedOn(item)),
                (L10n.FileInfo.rowSize, item.size.map(FileSizeFormat.string)),
                (L10n.Trash.staysFor, TrashRowText.timeLeft(item, now: now, calendar: calendar)),
            ].compactMap { label, value in value.map { (label, $0) } }
        }

        var body: some View {
            DSDynamicHeightSheet(maxHeightFraction: DSSheetHeight.tallFraction) {
                VStack(alignment: .leading, spacing: .space24) {
                    DSItemSheetHeader(
                        title: item.name,
                        subtitle: L10n.Trash.inTrash,
                        closeAccessibilityLabel: L10n.Common.close,
                        onClose: onClose
                    ) {
                        if item.isDirectory {
                            FolderTile(size: EmptyGuideTile.cardSize)
                        } else {
                            FileTypeIcon(kind: item.name.fileKind)
                                .frame(width: EmptyGuideTile.cardSize, height: EmptyGuideTile.cardSize)
                        }
                    }
                    if !item.isAvailable {
                        DSNote(L10n.Trash.unavailableNote, kind: .warning)
                    }
                    VStack(alignment: .leading, spacing: .space16) {
                        ForEach(facts, id: \.label) { fact in
                            if fact.label != facts.first?.label {
                                Divider()
                            }
                            DSTitleValueStack {
                                Text(fact.label).type(.body2(.regular), style: .secondary)
                            } value: {
                                Text(fact.value)
                                    .type(.body2(.regular), style: .primaryOnSurface)
                                    .multilineTextAlignment(.trailing)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .padding(.space16)
                    .dsCard()
                }
                .padding(.space24)
            } footer: {
                DSSheetFooter {
                    TrashItemButtons(
                        onRestore: item.isAvailable ? { onAction(.restore) } : nil,
                        onRestoreTo: item.isAvailable ? { onAction(.restoreTo) } : nil,
                        onDeletePermanently: { onAction(.deletePermanently) }
                    )
                }
            }
        }
    }

    #Preview("Item") {
        Color.clear.sheet(isPresented: .constant(true)) {
            TrashItemSheet(
                item: TrashPreviewData.items[1],
                now: .now,
                calendar: .current,
                onAction: { _ in },
                onClose: {}
            )
        }
    }

    #Preview("Unavailable, dark") {
        Color.clear.sheet(isPresented: .constant(true)) {
            TrashItemSheet(
                item: TrashPreviewData.items[2],
                now: .now,
                calendar: .current,
                onAction: { _ in },
                onClose: {}
            )
        }
        .preferredColorScheme(.dark)
    }
#endif
