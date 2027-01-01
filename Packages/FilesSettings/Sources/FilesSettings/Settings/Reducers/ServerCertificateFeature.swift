import ComposableArchitecture
import CoreModels
import Foundation
import NetworkClient

@Reducer
public struct ServerCertificateFeature {
    @CasePathable
    enum Phase: Equatable {
        case idle
        case checking
        case trusted
        case untrusted(PresentedCertificate)
        case changed(PresentedCertificate)
        case unreachable
        case notSaved

        var offered: PresentedCertificate? {
            switch self {
            case let .untrusted(certificate), let .changed(certificate): certificate
            case .idle, .checking, .trusted, .unreachable, .notSaved: nil
            }
        }
    }

    @ObservableState
    public struct State: Equatable {
        let serverURL: URL
        var phase = Phase.idle

        var isAvailable: Bool {
            serverURL.scheme == "https"
        }
    }

    public enum Action: Equatable, Sendable {
        case checkButtonTapped
        case reviewed(ServerCertificateReview)
        case trustButtonTapped
        case trustSaved(Bool)
        case dismissed
    }

    @Dependency(\.clientCertificateClient) var clientCertificateClient

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .checkButtonTapped:
                guard state.phase != .checking else { return .none }
                state.phase = .checking
                return .run { [client = clientCertificateClient, serverURL = state.serverURL] send in
                    await send(.reviewed(client.inspectServer(serverURL)))
                }

            case let .reviewed(review):
                state.phase = switch review {
                case .trusted: .trusted
                case let .untrusted(certificate): .untrusted(certificate)
                case let .changed(certificate): .changed(certificate)
                case .unreachable: .unreachable
                }
                return .none

            case .trustButtonTapped:
                guard let certificate = state.phase.offered else { return .none }
                state.phase = .checking
                return .run { [client = clientCertificateClient] send in
                    let isSaved = await (try? client.trustServer(certificate)) != nil
                    await send(.trustSaved(isSaved))
                }

            case let .trustSaved(isSaved):
                state.phase = isSaved ? .trusted : .notSaved
                return .none

            case .dismissed:
                guard state.phase.offered != nil else { return .none }
                state.phase = .idle
                return .none
            }
        }
    }
}
