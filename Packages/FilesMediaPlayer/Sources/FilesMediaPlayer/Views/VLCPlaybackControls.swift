import DesignSystem
import Localization
import NXTSwiftUI
import SwiftUI

private enum VLCPlaybackConstants {
    static let trackOpacity: Double = 0.3
    static let seekStepSeconds: Double = 10
}

extension VLCPlaybackControls where Artwork == EmptyView {
    init(controller: VLCPlaybackController) {
        self.init(controller: controller) { EmptyView() }
    }
}

struct VLCPlaybackControls<Artwork: View>: View {
    @Bindable var controller: VLCPlaybackController
    @ViewBuilder var artwork: Artwork

    var body: some View {
        VStack {
            Spacer()

            VStack(spacing: .space16) {
                artwork
                HStack(spacing: .space32) {
                    skipButton(
                        IconKit.skipBack,
                        label: L10n.Media.skipBack,
                        seconds: -VLCPlaybackConstants.seekStepSeconds
                    )
                    playButton
                    skipButton(
                        IconKit.skipForward,
                        label: L10n.Media.skipForward,
                        seconds: VLCPlaybackConstants.seekStepSeconds
                    )
                }
                .environment(\.layoutDirection, .leftToRight)
            }

            Spacer()

            HStack(spacing: .space12) {
                Group {
                    Text(controller.elapsedText)
                        .type(.caption(.regular))
                        .monospacedDigit()

                    VLCScrubBar(controller: controller)

                    Text(controller.remainingText)
                        .type(.caption(.regular))
                        .monospacedDigit()
                }
                .environment(\.layoutDirection, .leftToRight)

                VLCTrackMenu(
                    audioTracks: controller.audioTracks,
                    subtitleTracks: controller.subtitleTracks,
                    selectedAudioID: controller.selectedAudioID,
                    selectedSubtitleID: controller.selectedSubtitleID,
                    onSelectAudio: controller.selectAudio,
                    onSelectSubtitle: controller.selectSubtitle
                )

                PlaybackSpeedMenu(speed: $controller.speed) { speed in
                    PlaybackSpeedGlyph(speed: speed)
                        .frame(minWidth: .size44, minHeight: .size44)
                        .contentShape(Rectangle())
                }
            }
            .foregroundStyle(.white)
            .padding(.leading, .space16)
            .padding(.trailing, .space4)
            .background(.ultraThinMaterial, in: Capsule())
            .environment(\.colorScheme, .dark)
            .padding(.horizontal, .space16)
            .padding(.bottom, .space16)
        }
    }

    private var playButton: some View {
        Button {
            controller.togglePlayPause()
        } label: {
            Group {
                if controller.status == .buffering {
                    DSSpinner().tint(Color.white)
                } else {
                    controller.playPauseIcon.font(.system(size: .size24, weight: .bold))
                }
            }
            .frame(width: .size64, height: .size64)
            .glassCircle()
        }
        .buttonStyle(.plain)
        .accessibilityLabelWithTooltip(controller.playPauseLabel)
    }

    private func skipButton(_ icon: Image, label: String, seconds: Double) -> some View {
        Button {
            controller.seek(by: seconds)
        } label: {
            icon
                .font(.system(size: .size20, weight: .semibold))
                .frame(width: .size44, height: .size44)
                .glassCircle()
        }
        .buttonStyle(.plain)
        .accessibilityLabelWithTooltip(label)
    }
}

private extension View {
    func glassCircle() -> some View {
        foregroundStyle(.white)
            .background(.ultraThinMaterial, in: Circle())
            .environment(\.colorScheme, .dark)
    }
}

/// Seek bar that jumps on tap and follows a drag: `DragGesture(minimumDistance: 0)` fires on
/// both, unlike SwiftUI's `Slider` which only seeks when the thumb itself is dragged. The seek is
/// committed continuously; `setScrubbing` freezes incoming time updates so the thumb doesn't fight
/// the finger.
private struct VLCScrubBar: View {
    let controller: VLCPlaybackController
    @GestureState private var isDragging = false

    private let trackHeight: CGFloat = 3
    private let thumbSize: CGFloat = .size12
    private let hitHeight: CGFloat = .size44

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let progress = CGFloat(min(max(controller.position, 0), 1))

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(VLCPlaybackConstants.trackOpacity))
                    .frame(height: trackHeight)

                Capsule()
                    .fill(Color.accent)
                    .frame(width: width * progress, height: trackHeight)

                Circle()
                    .fill(Color.white)
                    .frame(width: thumbSize, height: thumbSize)
                    .offset(x: width * progress - thumbSize / 2)
            }
            .frame(height: hitHeight)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($isDragging) { _, isDragging, _ in isDragging = true }
                    .onChanged { value in
                        controller.scrub(to: Float(min(max(value.location.x / width, 0), 1)))
                    }
            )
            .onChange(of: isDragging) { _, isDragging in controller.setScrubbing(isDragging) }
        }
        .frame(height: hitHeight)
        .environment(\.layoutDirection, .leftToRight)
        // A drag only bar for the pointer; VoiceOver hears where playback is and swipes to seek.
        .accessibilityElement()
        .accessibilityLabel(L10n.Media.position)
        .accessibilityValue(L10n.Media.positionValue(controller.elapsedText, controller.durationText))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: controller.seek(by: VLCPlaybackConstants.seekStepSeconds)
            case .decrement: controller.seek(by: -VLCPlaybackConstants.seekStepSeconds)
            @unknown default: break
            }
        }
    }
}

#Preview("Tracks to choose") {
    let controller = VLCPlaybackController()
    controller.audioTracks = [VLCTrackChoice(id: 1, name: "English"), VLCTrackChoice(id: 2, name: "Français")]
    controller.subtitleTracks = [VLCTrackChoice(id: -1, name: "Disable"), VLCTrackChoice(id: 3, name: "English")]
    controller.status = .ready
    return VLCPlaybackControls(controller: controller)
        .background(Color.black)
}

#Preview("Controls") {
    VLCPlaybackControls(controller: VLCPlaybackController())
        .background(Color.black)
}

/// Audio and subtitle choices for the open media, shown only when it has more than one of either.
private struct VLCTrackMenu: View {
    let audioTracks: [VLCTrackChoice]
    let subtitleTracks: [VLCTrackChoice]
    let selectedAudioID: Int32
    let selectedSubtitleID: Int32
    let onSelectAudio: @MainActor (Int32) -> Void
    let onSelectSubtitle: @MainActor (Int32) -> Void

    var body: some View {
        if VLCPlaybackController.hasChoices(audio: audioTracks, subtitles: subtitleTracks) {
            Menu {
                if audioTracks.count > 1 {
                    Picker(L10n.Media.audioTrack, selection: audioBinding) {
                        ForEach(audioTracks) { Text($0.title).tag($0.id) }
                    }
                }
                if subtitleTracks.contains(where: { $0.id >= 0 }) {
                    Picker(L10n.Media.subtitles, selection: subtitleBinding) {
                        ForEach(subtitleTracks) { Text($0.title).tag($0.id) }
                    }
                }
            } label: {
                IconKit.subtitles
                    .foregroundStyle(.white)
                    .frame(minWidth: .size44, minHeight: .size44)
            }
            .accessibilityLabel(L10n.Media.tracks)
        }
    }

    private var audioBinding: Binding<Int32> {
        .forwarding(selectedAudioID, to: onSelectAudio)
    }

    private var subtitleBinding: Binding<Int32> {
        .forwarding(selectedSubtitleID, to: onSelectSubtitle)
    }
}
