#if os(macOS)
    import AppKit
    import CoreModels
    import DesignSystem
    import FilesSupport
    import Localization
    import SwiftUI

    private enum Metrics {
        static let ringSize: CGFloat = .size16
        static let ringLineWidth: CGFloat = .borderWidthStrong
        /// The progress ring sits just outside the glyph.
        static let ringFrameSize: CGFloat = ringSize + .size6
    }

    struct MacToolbarRingGlyph: View {
        let glyph: Image
        let progress: Double?
        let hasFailures: Bool

        var body: some View {
            ZStack {
                (hasFailures && progress == nil ? IconKit.error : glyph)
                    .toolbarGlyph()
                    .foregroundStyle(
                        hasFailures && progress == nil
                            ? AnyShapeStyle(Color.negativeText)
                            : AnyShapeStyle(ForegroundStyle())
                    )
                if let progress {
                    MacProgressRing(progress: progress, lineWidth: Metrics.ringLineWidth)
                        .frame(width: Metrics.ringFrameSize, height: Metrics.ringFrameSize)
                }
            }
        }
    }

    public struct MacUploadsActivity {
        let progress: Double?
        let failedCount: Int
        let open: () -> Void

        public init(progress: Double?, failedCount: Int, open: @escaping () -> Void) {
            self.progress = progress
            self.failedCount = failedCount
            self.open = open
        }
    }

    public struct MacUploadsActivityButton: View {
        let activity: MacUploadsActivity

        public init(activity: MacUploadsActivity) {
            self.activity = activity
        }

        public var body: some View {
            Button(action: activity.open) {
                MacToolbarRingGlyph(
                    glyph: IconKit.upload,
                    progress: activity.progress,
                    hasFailures: activity.failedCount > 0
                )
            }
            .buttonStyle(.toolbarCircle)
            .accessibilityLabelWithTooltip(L10n.Uploads.navigationTitle)
            .accessibilityValue(
                activity.progress?.formatted(.percent.precision(.fractionLength(0)))
                    ?? (activity.failedCount > 0 ? TransferFailureText.uploads(activity.failedCount) : "")
            )
            .accessibilityIdentifier(AccessibilityIdentifiers.Browse.uploadMenu)
        }
    }

    public struct MacDownloadsActivity {
        let progress: Double?
        let hasFailures: Bool
        let failureTitle: String
        let open: () -> Void

        public init(progress: Double?, hasFailures: Bool, failureTitle: String, open: @escaping () -> Void) {
            self.progress = progress
            self.hasFailures = hasFailures
            self.failureTitle = failureTitle
            self.open = open
        }
    }

    public struct MacDownloadsActivityButton: View {
        let activity: MacDownloadsActivity

        public init(activity: MacDownloadsActivity) {
            self.activity = activity
        }

        public var body: some View {
            Button(action: activity.open) {
                MacToolbarRingGlyph(
                    glyph: IconKit.download,
                    progress: activity.progress,
                    hasFailures: activity.hasFailures
                )
            }
            .accessibilityLabelWithTooltip(L10n.DownloadQueue.navigationTitle)
            .accessibilityValue(
                activity.progress?.formatted(.percent.precision(.fractionLength(0)))
                    ?? (activity.hasFailures ? activity.failureTitle : "")
            )
        }
    }

    #Preview("Uploads button") {
        HStack(spacing: .space8) {
            MacUploadsActivityButton(activity: MacUploadsActivity(progress: 0.4, failedCount: 0) {})
            MacUploadsActivityButton(activity: MacUploadsActivity(progress: nil, failedCount: 2) {})
        }
        .padding(.space24)
    }

    #Preview("Ring glyph") {
        HStack(spacing: .space16) {
            MacToolbarRingGlyph(glyph: IconKit.transfers, progress: 0.65, hasFailures: false)
            MacToolbarRingGlyph(glyph: IconKit.transfers, progress: nil, hasFailures: true)
            MacToolbarRingGlyph(glyph: IconKit.upload, progress: nil, hasFailures: false)
        }
        .padding(.space24)
    }

    #Preview("Downloads button") {
        HStack(spacing: .space8) {
            MacDownloadsActivityButton(
                activity: MacDownloadsActivity(progress: 0.4, hasFailures: false, failureTitle: "") {}
            )
            MacDownloadsActivityButton(
                activity: MacDownloadsActivity(
                    progress: nil,
                    hasFailures: true,
                    failureTitle: TransferFailureText.downloads(2)
                ) {}
            )
        }
        .padding(.space24)
    }
#endif
