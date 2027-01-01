import CoreModels
import Localization

extension TrashZone.Kind {
    func label(name: String, ownerName: String?) -> String {
        switch self {
        case .personal: L10n.TrashSettings.zoneKindPersonal(ownerName ?? name)
        case .userVolume: L10n.TrashSettings.zoneKindUserVolume(name)
        case .volume: name
        }
    }
}
