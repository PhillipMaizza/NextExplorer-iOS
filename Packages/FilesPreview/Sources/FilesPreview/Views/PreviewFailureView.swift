import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SampleData
import SwiftUI

public struct PreviewFallback: Equatable {
    let item: FileItem
    let serverURL: URL

    public init(
        item: FileItem,
        serverURL: URL
    ) {
        self.item = item
        self.serverURL = serverURL
    }
}

public extension EnvironmentValues {
    @Entry var previewFallback: PreviewFallback?
    @Entry var previewDownload: PreviewDownload?
}

public struct PreviewDownload: Equatable {
    let id: FileItem.ID
    let perform: () -> Void

    public init(
        id: FileItem.ID,
        perform: @escaping () -> Void
    ) {
        self.id = id
        self.perform = perform
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id
    }
}

#if os(iOS)
    private enum Metrics {
        static let nameLines = 2
        static let pictureSize: CGFloat = 160
        static let backdropSize: CGFloat = 640
        static let blurRadius: CGFloat = .space48
        static let blurOpacity: Double = 0.45
        static let noticeIconSize: CGFloat = .size16
    }

    struct PagePreviewFallback: ViewModifier {
        let item: FileItem
        let serverURL: URL
        @Environment(\.screen) private var screen
        @Environment(\.previewFallback) private var previewFallback

        func body(content: Content) -> some View {
            content.environment(
                \.previewFallback,
                screen.usesPadDesign ? PreviewFallback(item: item, serverURL: serverURL) : previewFallback
            )
        }
    }

    struct PreviewFailureView: View {
        let item: FileItem
        let serverURL: URL
        let message: String
        var onRetry: (() -> Void)?

        @Environment(\.previewDownload) private var onDownload
        @Environment(\.screen) private var screen

        private var facts: String {
            [item.previewTypeText, item.size > .zero ? FileSizeFormat.string(item.size) : nil]
                .compactMap(\.self)
                .joined(separator: InspectorMetrics.separator)
        }

        private var hasThumbnail: Bool {
            item.isImage || item.isVideo
        }

        var body: some View {
            ZStack {
                if hasThumbnail {
                    FileTile(
                        item: item,
                        serverURL: serverURL,
                        size: Metrics.backdropSize,
                        shouldShowPlayBadge: false
                    )
                    .blur(radius: Metrics.blurRadius)
                    .opacity(Metrics.blurOpacity)
                    .accessibilityHidden(true)
                }
                VStack(spacing: .space12) {
                    FileTile(item: item, serverURL: serverURL, size: Metrics.pictureSize, shouldShowPlayBadge: false)
                        .accessibilityHidden(true)
                    Text(item.name)
                        .type(.subtitle1)
                        .multilineTextAlignment(.center)
                        .lineLimit(Metrics.nameLines)
                        .truncationMode(.middle)
                        .padding(.top, .space4)
                    Text(facts)
                        .type(.body3(.regular), style: .secondary)
                        .monospacedDigit()
                    Label {
                        Text(message)
                    } icon: {
                        IconKit.error
                            .resizable()
                            .scaledToFit()
                            .frame(width: Metrics.noticeIconSize, height: Metrics.noticeIconSize)
                            .foregroundStyle(Color.negative)
                    }
                    .type(.body3(.regular), style: .secondary)
                    .multilineTextAlignment(.center)
                    HStack(spacing: .space8) {
                        if let onRetry {
                            if screen.usesPadDesign {
                                Button(L10n.Common.retry, action: onRetry)
                                    .buttonStyle(.ds(.secondary))
                            } else {
                                RetryLinkButton(action: onRetry)
                            }
                        }
                        if let onDownload {
                            Button(L10n.Browse.actionDownload, action: onDownload.perform)
                                .buttonStyle(.ds(.secondary))
                        }
                    }
                    .padding(.top, .space8)
                }
                .padding(.space24)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
        }
    }

    private enum PreviewFixture {
        static let serverURL = SampleServer.cloudURL
        static let item = FileItem(
            name: "Beach.jpg",
            path: SampleName.documents,
            dateModified: .distantPast,
            size: 3_100_000,
            kind: "jpg"
        )
    }

    #Preview("Image failed, retry and download") {
        PreviewFailureView(
            item: PreviewFixture.item,
            serverURL: PreviewFixture.serverURL,
            message: L10n.Gallery.loadFailed,
            onRetry: {}
        )
        .environment(\.previewDownload, PreviewDownload(id: "", perform: {}))
    }

    #Preview("Image failed, no retry") {
        PreviewFailureView(
            item: PreviewFixture.item,
            serverURL: PreviewFixture.serverURL,
            message: L10n.Gallery.loadFailed
        )
    }
#endif
