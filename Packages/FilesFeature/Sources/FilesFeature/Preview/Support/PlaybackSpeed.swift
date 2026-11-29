import DesignSystem
import Localization
import SwiftUI

enum PlaybackSpeed: Float, CaseIterable, Identifiable {
    case half = 0.5
    case normal = 1
    case quarterFaster = 1.25
    case halfFaster = 1.5
    case double = 2

    var id: Float {
        rawValue
    }

    var label: String {
        L10n.Media.speedValue(rawValue.formatted())
    }
}

struct PlaybackSpeedMenu<Label: View>: View {
    @Binding var speed: PlaybackSpeed
    @ViewBuilder var label: (PlaybackSpeed) -> Label

    var body: some View {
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

extension PlaybackSpeedMenu where Label == PlaybackSpeedGlyph {
    init(speed: Binding<PlaybackSpeed>) {
        self.init(speed: speed) { PlaybackSpeedGlyph(speed: $0) }
    }
}

struct PlaybackSpeedGlyph: View {
    let speed: PlaybackSpeed

    var body: some View {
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
