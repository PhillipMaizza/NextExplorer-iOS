#if os(macOS)
    import DesignSystem
    import SwiftUI

    /// macOS GIF player: decodes the capped frame set off the main actor, then steps through it on
    /// the display timeline at the loop's uniform frame rate.
    struct AnimatedImageView: View {
        let fileURL: URL

        @State private var frames: AnimatedImageDecoder.Frames?

        var body: some View {
            Group {
                if let frames, frames.images.count > 1 {
                    // Ticks once per frame, not at the display's refresh rate.
                    TimelineView(.animation(
                        minimumInterval: frames
                            .duration / Double(frames.images.count)
                    )) { timeline in
                        frameImage(frames.images[frameIndex(at: timeline.date, in: frames)])
                    }
                } else if let frame = frames?.images.first {
                    frameImage(frame)
                } else {
                    Color.clear
                }
            }
            .task(id: fileURL) {
                let url = fileURL
                let decoded = await Task.detached(priority: .userInitiated) {
                    AnimatedImageDecoder.decode(at: url)
                }.value
                guard !Task.isCancelled else { return }
                frames = decoded
            }
        }

        private func frameImage(_ image: CGImage) -> some View {
            Image(decorative: image, scale: 1)
                .resizable()
                .scaledToFit()
        }

        private func frameIndex(at date: Date, in frames: AnimatedImageDecoder.Frames) -> Int {
            guard frames.duration > 0 else { return 0 }
            let elapsed = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: frames.duration)
            let progress = elapsed / frames.duration
            return min(frames.images.count - 1, Int(progress * Double(frames.images.count)))
        }
    }

    #Preview {
        AnimatedImageView(
            fileURL: URL(
                fileURLWithPath: "/System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/GenericDocumentIcon.icns"
            )
        )
        .previewCanvas(.dialog)
    }
#endif
