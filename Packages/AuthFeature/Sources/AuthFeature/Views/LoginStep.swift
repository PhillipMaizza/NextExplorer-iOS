import Localization

enum LoginStep: Int, CaseIterable, Hashable {
    case server = 1
    case logIn
    case code

    init(page: LoginFormFeature.Page) {
        switch page {
        case .server: self = .server
        case .credentials: self = .logIn
        case .secondFactor: self = .code
        }
    }

    static func visible(on page: LoginFormFeature.Page) -> [Self] {
        switch page {
        case .secondFactor: allCases
        case .server, .credentials: [.server, .logIn]
        }
    }

    var page: LoginFormFeature.Page {
        switch self {
        case .server: .server
        case .logIn: .credentials
        case .code: .secondFactor
        }
    }

    var title: String {
        switch self {
        case .server: L10n.Login.stepServer
        case .logIn: L10n.Login.stepLogIn
        case .code: L10n.Login.stepCode
        }
    }

    func state(current: Self) -> LoginStepState {
        if rawValue < current.rawValue {
            return .done
        }
        return self == current ? .current : .upcoming
    }
}

enum LoginStepState: Equatable {
    case done
    case current
    case upcoming
}
