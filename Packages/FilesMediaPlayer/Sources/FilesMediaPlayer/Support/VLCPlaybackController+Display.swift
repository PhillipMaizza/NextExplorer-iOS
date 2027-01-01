import DesignSystem
import Localization
import SwiftUI

extension VLCPlaybackController {
    var playPauseIcon: Image {
        isPlaying ? IconKit.pause : IconKit.play
    }

    var playPauseLabel: String {
        isPlaying ? L10n.Media.pause : L10n.Media.play
    }
}
