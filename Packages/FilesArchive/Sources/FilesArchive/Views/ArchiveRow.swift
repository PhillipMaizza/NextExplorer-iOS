#if os(iOS)
    import CoreModels
    import DesignSystem
    import FilesSupport
    import SwiftUI

    struct ArchiveRow: View {
        let entry: ArchiveListingEntry
        var isOpening = false

        var body: some View {
            HStack(spacing: .space8) {
                FileRowView(
                    name: entry.name,
                    isDirectory: entry.isDirectory,
                    subtitle: undatedSize,
                    kind: entry.kind,
                    customIcon: entry.isEncrypted ? IconKit.lock : nil,
                    customIconTint: entry.isEncrypted ? Color.secondaryDS : nil,
                    isOpening: isOpening,
                    dateModified: entry.dateModified,
                    size: entry.size
                )
                if entry.isDirectory {
                    DSChevron()
                }
            }
            .contentShape(Rectangle())
            .accessibilityElement(children: .combine)
        }

        private var undatedSize: String? {
            entry.dateModified == nil && !entry.isDirectory ? entry.size.map(FileSizeFormat.string) : nil
        }
    }

    #Preview {
        DSGroupedList {
            ArchiveRow(entry: ArchiveListingEntry(path: "Photos", name: "Photos", isDirectory: true, size: nil))
            ArchiveRow(entry: ArchiveListingEntry(
                path: "cover.jpg",
                name: "cover.jpg",
                isDirectory: false,
                size: 820_000,
                dateModified: Date(timeIntervalSince1970: 1_797_000_000)
            ))
            ArchiveRow(entry: ArchiveListingEntry(
                path: "secret.pdf",
                name: "secret.pdf",
                isDirectory: false,
                size: 640_000,
                isEncrypted: true
            ))
        }
    }
#endif
