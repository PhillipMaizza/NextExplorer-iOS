import Localization

public enum SettingsFailure: Equatable, Sendable {
    case load(String)
    case save(String)

    var message: String {
        switch self {
        case let .load(message), let .save(message): message
        }
    }

    var title: String {
        switch self {
        case .load: L10n.Common.loadFailedTitle
        case .save: L10n.Common.saveFailedTitle
        }
    }
}
