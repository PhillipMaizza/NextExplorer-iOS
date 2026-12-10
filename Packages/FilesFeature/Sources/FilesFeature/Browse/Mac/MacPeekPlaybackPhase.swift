enum MacPeekPlaybackPhase {
    case idle
    case playing

    var isPlaying: Bool {
        self == .playing
    }
}
