import Localization

extension ServerDetailsFeature.NameError {
    var message: String {
        switch self {
        case .empty: L10n.ServerDetails.nameErrorEmpty
        }
    }
}
