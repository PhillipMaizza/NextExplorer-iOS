enum ArchiveControlsPhase {
    case shown
    case hidden

    var isHidden: Bool {
        self == .hidden
    }

    var toggled: ArchiveControlsPhase {
        isHidden ? .shown : .hidden
    }
}
