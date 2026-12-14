import Localization

public enum PlaybackSpeed: Float, CaseIterable, Identifiable {
    case half = 0.5
    case normal = 1
    case quarterFaster = 1.25
    case halfFaster = 1.5
    case double = 2

    public var id: Float {
        rawValue
    }

    var label: String {
        L10n.Media.speedValue(rawValue.formatted())
    }
}
