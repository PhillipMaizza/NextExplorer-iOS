import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct PreviewFallback: Equatable {
    let item: FileItem
    let serverURL: URL
}

extension EnvironmentValues {
    @Entry var previewFallback: PreviewFallback?
    @Entry var previewDownload: (() -> Void)?
}

#if os(iOS)
    private enum Metrics {
        static let pictureSize: CGFloat = 160
        static let backdropSize: CGFloat = 640
        static let blurRadius: CGFloat = .space48
        static let blurOpacity: Double = 0.45
        static let noticeIconSize: CGFloat = .size16
    }

    struct PreviewFailureView: View {
        let item: FileItem
        let serverURL: URL
        let message: String
        var onRetry: (() -> Void)?

        @Environment(\.previewDownload) private var onDownload

        private var facts: String {
            [item.previewTypeText, item.size > .zero ? FileSizeFormat.string(item.size) : nil]
                .compactMap(\.self)
                .joined(separator: " · ")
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
                        .lineLimit(2)
                        .truncationMode(.middle)
                        .padding(.top, .space4)
                    Text(facts)
                        .type(.body3(.regular), style: .secondary)
                        .monospacedDigit()
                    Label {
                        Text(message)
                    } icon: {
                        IconKit.warning
                            .resizable()
                            .scaledToFit()
                            .frame(width: Metrics.noticeIconSize, height: Metrics.noticeIconSize)
                            .foregroundStyle(Color.negative)
                    }
                    .type(.body3(.regular), style: .secondary)
                    .multilineTextAlignment(.center)
                    HStack(spacing: .space8) {
                        if let onRetry {
                            Button(L10n.Common.retry, action: onRetry)
                                .buttonStyle(.macDS(.primary))
                        }
                        if let onDownload {
                            Button(L10n.Browse.actionDownload, action: onDownload)
                                .buttonStyle(.macDS(.outline))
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
        static let serverURL = URL(string: "https://cloud.example.com") ?? URL(fileURLWithPath: "/")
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
        .environment(\.previewDownload) {}
    }

    #Preview("Image failed, no retry") {
        PreviewFailureView(
            item: PreviewFixture.item,
            serverURL: PreviewFixture.serverURL,
            message: L10n.Gallery.loadFailed
        )
    }
#endif
