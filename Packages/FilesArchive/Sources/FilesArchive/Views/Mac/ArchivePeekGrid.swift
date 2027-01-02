#if os(macOS)
    import CoreModels
    import DesignSystem
    import FilesSupport
    import SwiftUI

    struct ArchivePeekGrid: View {
        let entries: [ArchiveListingEntry]
        var thumbnails: [String: ArchiveThumbnail] = [:]
        var highlightedPath: String?
        var loadThumbnail: (ArchiveListingEntry) async -> Void = { _ in }
        let onOpen: (ArchiveListingEntry) -> Void

        var body: some View {
            ScrollViewReader { proxy in
                ScrollView { grid }
                    .onChange(of: highlightedPath) { _, path in
                        if let path {
                            proxy.scrollTo(path)
                        }
                    }
            }
        }

        private var grid: some View {
            LazyVGrid(
                columns: Array(
                    repeating: GridItem(.flexible(), spacing: .space16),
                    count: MacPeekMetrics.columns
                ),
                spacing: .space16
            ) {
                ForEach(entries) { entry in
                    Button {
                        onOpen(entry)
                    } label: {
                        ArchivePeekTile(
                            entry: entry,
                            thumbnail: thumbnails[entry.path]?.image,
                            loadThumbnail: { await loadThumbnail(entry) }
                        )
                    }
                    .buttonStyle(.plain)
                    .overlay {
                        RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
                            .strokeBorder(Color.accent, lineWidth: .borderWidthFocused)
                            .padding(-.space4)
                            .opacity(entry.path == highlightedPath ? 1 : 0)
                    }
                    .accessibilityAddTraits(entry.path == highlightedPath ? .isSelected : [])
                    .id(entry.path)
                }
            }
            .padding(.space24)
        }
    }

    struct ArchivePeekTile: View {
        let entry: ArchiveListingEntry
        var thumbnail: CGImage?
        let loadThumbnail: () async -> Void

        var body: some View {
            VStack(spacing: .space8) {
                RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
                    .fill(Color.regularSegment)
                    .aspectRatio(MacPeekMetrics.tileAspect, contentMode: .fit)
                    .overlay {
                        if let thumbnail {
                            Image(decorative: thumbnail, scale: 1)
                                .resizable()
                                .scaledToFill()
                        } else if entry.isEncrypted {
                            IconKit.lock
                                .iconFrame(.size24)
                                .foregroundStyle(Color.secondaryDS)
                        } else {
                            ItemTile(kind: entry.kind, isDirectory: entry.isDirectory, size: MacPeekMetrics.iconSize)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: .radiusControl, style: .continuous))
                    .task(id: entry.path) { await loadThumbnail() }
                VStack(spacing: .space2) {
                    Text(entry.name)
                        .type(.body3(.semibold))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(ArchivePeekText.detail(entry))
                        .type(.caption(.regular), style: .secondary)
                        .lineLimit(1)
                }
            }
            .contentShape(Rectangle())
            .accessibilityElement(children: .combine)
        }
    }

    #Preview("Archive grid") {
        ArchivePeekGrid(
            entries: [
                ArchiveListingEntry(
                    path: SampleName.photos,
                    name: SampleName.photos,
                    isDirectory: true,
                    size: nil
                ),
                ArchiveListingEntry(path: "cover.jpg", name: "cover.jpg", isDirectory: false, size: 820_000),
                ArchiveListingEntry(
                    path: "Guidelines.pdf",
                    name: "Guidelines.pdf",
                    isDirectory: false,
                    size: 2_400_000
                ),
                ArchiveListingEntry(
                    path: "Contract.pdf",
                    name: "Contract.pdf",
                    isDirectory: false,
                    size: 640_000,
                    isEncrypted: true
                ),
                ArchiveListingEntry(
                    path: SampleName.readme,
                    name: SampleName.readme,
                    isDirectory: false,
                    size: 3_000
                ),
            ],
            onOpen: { _ in }
        )
        .frame(width: MacPeekMetrics.previewWidth, height: MacPeekMetrics.previewHeight)
        .background(Color.regularCard)
    }
#endif
