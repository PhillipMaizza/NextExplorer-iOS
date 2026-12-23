#if os(macOS)
    import AppKit
    import SwiftUI

    private enum Metrics {
        static let barHeight: CGFloat = 10
        static let barInset: CGFloat = 12
        static let barBottom: CGFloat = 8
        /// The empty track dims the icon under it, so the accent fill reads on any icon color.
        static let trackOpacity: Double = .opacityHalf
        /// The bar redraws only when it moves by a whole percent, not on every received chunk.
        static let progressSteps: Double = 100
    }

    /// Upload progress on the Dock icon: a badge with the files still to go and a bar under the
    /// icon, both cleared once the queue drains. The Dock keeps showing it while the app is in
    /// the background, which is exactly when a long upload needs watching.
    public struct MacDockUploadStatus: ViewModifier {
        let remaining: Int
        let progress: Double?

        public init(remaining: Int, progress: Double?) {
            self.remaining = remaining
            self.progress = progress
        }

        /// The progress in whole percents: the Dock tile redraws far less often than uploads
        /// report bytes.
        private var steppedProgress: Double? {
            progress.map(Self.stepped)
        }

        static func stepped(_ progress: Double) -> Double {
            (progress * Metrics.progressSteps).rounded() / Metrics.progressSteps
        }

        public func body(content: Content) -> some View {
            content
                .onChange(of: remaining, initial: true) { _, _ in update() }
                .onChange(of: steppedProgress) { _, _ in update() }
                // Signing out or switching accounts mid upload tears this window's shell down
                // before the queue drains; the Dock must not keep a badge for it.
                .onDisappear { Self.clear() }
        }

        private static func clear() {
            let dockTile = NSApp.dockTile
            dockTile.badgeLabel = nil
            dockTile.contentView = nil
            dockTile.display()
        }

        private func update() {
            let dockTile = NSApp.dockTile
            dockTile.badgeLabel = remaining > 0 ? remaining.formatted() : nil
            if let progress = steppedProgress, remaining > 0 {
                // A view made without a frame draws into an empty rect, so it gets the tile's size.
                let view = dockTile.contentView as? DockProgressView
                    ?? DockProgressView(frame: NSRect(origin: .zero, size: dockTile.size))
                view.progress = progress
                dockTile.contentView = view
            } else {
                dockTile.contentView = nil
            }
            dockTile.display()
        }
    }

    private final class DockProgressView: NSView {
        var progress: Double = 0 {
            didSet { needsDisplay = true }
        }

        override func draw(_: NSRect) {
            NSApp.applicationIconImage?.draw(in: bounds)
            let track = NSRect(
                x: Metrics.barInset,
                y: Metrics.barBottom,
                width: bounds.width - Metrics.barInset * 2,
                height: Metrics.barHeight
            )
            NSColor.black.withAlphaComponent(Metrics.trackOpacity).setFill()
            NSBezierPath(roundedRect: track, xRadius: track.height / 2, yRadius: track.height / 2).fill()
            var fill = track
            fill.size.width = track.width * min(max(progress, 0), 1)
            NSColor.controlAccentColor.setFill()
            NSBezierPath(roundedRect: fill, xRadius: fill.height / 2, yRadius: fill.height / 2).fill()
        }
    }

    #Preview("Idle") {
        Text(verbatim: "No uploads running")
            .padding(.space24)
            .modifier(MacDockUploadStatus(remaining: 0, progress: nil))
    }
#endif
