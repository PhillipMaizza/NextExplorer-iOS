import Localization
import NetworkClient

struct GuideStatus: Equatable {
    let chip: String
    let name: String?

    static func code(_ code: Int) -> GuideStatus {
        GuideStatus(chip: String(code), name: name(of: code))
    }

    private static func name(of code: Int) -> String? {
        switch HTTPStatus(rawValue: code) {
        case .forbidden: L10n.EmptyGuide.status403
        case .notFound: L10n.EmptyGuide.status404
        case .internalServerError: L10n.EmptyGuide.status500
        case .badGateway: L10n.EmptyGuide.status502
        case .serviceUnavailable: L10n.EmptyGuide.status503
        case .gatewayTimeout: L10n.EmptyGuide.status504
        default: nil
        }
    }
}

extension ListingFailedVariant {
    static var statusCodePattern: Regex<(Substring, Substring)> {
        /\s*\((\d{3})\)/
    }

    func status(message: String) -> GuideStatus? {
        switch self {
        case .folderMissing: .code(HTTPStatus.notFound.rawValue)
        case .noAccess: .code(HTTPStatus.forbidden.rawValue)
        case .serverProblem,
             .other: message.firstMatch(of: Self.statusCodePattern).flatMap { Int($0.1) }.map(GuideStatus.code)
        case .offline: GuideStatus(chip: L10n.Tab.offline, name: L10n.EmptyGuide.noConnection)
        case .unreachable: GuideStatus(chip: L10n.EmptyGuide.noResponse, name: nil)
        case .clientCertificate, .sessionExpired: nil
        }
    }
}
