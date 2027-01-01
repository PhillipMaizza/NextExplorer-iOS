#if os(macOS)
    import CoreModels
    import DesignSystem
    import FilesSupport
    import Localization
    import SampleData
    import SwiftUI

    private enum Metrics {
        static let nameLines = 2
        static let pictureSize: CGFloat = 160
    }

    @MainActor
    extension FileItem {
        var macPeekFacts: String {
            [previewTypeText, size > .zero ? FileSizeFormat.string(size) : nil]
                .compactMap(\.self)
                .joined(separator: InspectorMetrics.separator)
        }
    }

    public struct MacPeekFileSummary: View {
        let item: FileItem
        let serverURL: URL
        var message: String?
        var onRetry: (() -> Void)?

        public init(
            item: FileItem,
            serverURL: URL,
            message: String? = nil,
            onRetry: (() -> Void)? = nil
        ) {
            self.item = item
            self.serverURL = serverURL
            self.message = message
            self.onRetry = onRetry
        }

        public var body: some View {
            VStack(spacing: .space12) {
                FileTile(item: item, serverURL: serverURL, size: Metrics.pictureSize, shouldShowPlayBadge: false)
                    .accessibilityHidden(true)
                Text(item.name)
                    .type(.subtitle1)
                    .multilineTextAlignment(.center)
                    .lineLimit(Metrics.nameLines)
                    .truncationMode(.middle)
                    .padding(.top, .space4)
                Text(item.macPeekFacts)
                    .type(.body3(.regular), style: .secondary)
                    .monospacedDigit()
                if let notice = message {
                    DSNote(notice, kind: .error, surface: .text, alignment: .center)
                }
                actions
                    .padding(.top, .space8)
            }
            .padding(.space24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }

        private var actions: some View {
            HStack(alignment: .top, spacing: .space12) {
                if let onRetry {
                    Button(L10n.Common.retry, action: onRetry)
                        .buttonStyle(.ds(.secondary))
                }
                MacOpenWithSplitButton(source: .remote(item, serverURL: serverURL))
            }
        }
    }

    private enum PreviewFixture {
        static let serverURL = SampleServer.cloudURL

        static func item(_ name: String, kind: String, size: Int64 = 3_100_000) -> FileItem {
            FileItem(name: name, path: SampleName.documents, dateModified: .distantPast, size: size, kind: kind)
        }

        @MainActor
        static func summary(_ item: FileItem, message: String? = nil, onRetry: (() -> Void)? = nil) -> some View {
            MacPeekFileSummary(item: item, serverURL: serverURL, message: message, onRetry: onRetry)
                .frame(width: MacPeekMetrics.previewWidth, height: MacPeekMetrics.previewHeight)
                .background(Color.regularCard)
        }
    }

    #Preview("No preview") {
        PreviewFixture.summary(PreviewFixture.item("Keynote deck.key", kind: "key"))
    }

    #Preview("Image failed") {
        PreviewFixture.summary(
            PreviewFixture.item("Beach.jpg", kind: "jpg"),
            message: L10n.Gallery.loadFailed,
            onRetry: {}
        )
    }

    #Preview("Unknown size") {
        PreviewFixture.summary(PreviewFixture.item("invoice.pdf", kind: "pdf", size: .zero))
    }

    #Preview("Long name") {
        PreviewFixture.summary(
            PreviewFixture.item("Quarterly planning workshop notes final revised version two.docx", kind: "docx"),
            message: L10n.EmptyState.loadFailed,
            onRetry: {}
        )
    }
#endif
