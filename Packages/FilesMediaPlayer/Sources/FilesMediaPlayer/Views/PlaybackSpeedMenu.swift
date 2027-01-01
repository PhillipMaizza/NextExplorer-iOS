import DesignSystem
import Localization
import SwiftUI

public struct PlaybackSpeedMenu<Label: View>: View {
    @Binding private var speed: PlaybackSpeed
    @ViewBuilder private var label: (PlaybackSpeed) -> Label

    public init(speed: Binding<PlaybackSpeed>, @ViewBuilder label: @escaping (PlaybackSpeed) -> Label) {
        _speed = speed
        self.label = label
    }

    public var body: some View {
        Menu {
            Section(L10n.Media.playbackSpeed) {
                Picker(L10n.Media.playbackSpeed, selection: $speed) {
                    ForEach(PlaybackSpeed.allCases.reversed()) { Text($0.label).tag($0) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }
        } label: {
            label(speed)
        }
        .menuIndicator(.hidden)
        #if os(macOS)
            .menuStyle(.button)
            .buttonStyle(.plain)
        #endif
            .accessibilityLabel(L10n.Media.playbackSpeed)
            .accessibilityValue(speed.label)
    }
}

public extension PlaybackSpeedMenu where Label == PlaybackSpeedGlyph {
    init(speed: Binding<PlaybackSpeed>) {
        self.init(speed: speed) { PlaybackSpeedGlyph(speed: $0) }
    }
}

public struct PlaybackSpeedGlyph: View {
    private let speed: PlaybackSpeed

    public init(speed: PlaybackSpeed) {
        self.speed = speed
    }

    public var body: some View {
        if speed == .normal {
            IconKit.speed
        } else {
            Text(speed.label)
                .type(.caption(.semibold))
                .monospacedDigit()
        }
    }
}

#Preview("Speeds") {
    @Previewable @State var speed = PlaybackSpeed.halfFaster
    HStack(spacing: .space24) {
        PlaybackSpeedMenu(speed: .constant(.normal))
        PlaybackSpeedMenu(speed: $speed)
    }
    .padding(.space24)
}
