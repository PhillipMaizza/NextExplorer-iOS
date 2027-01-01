import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import Localization
import NetworkClient

@Reducer
public struct LoginCertificateFeature {
    enum CancelID {
        case lookup
    }

    @Reducer
    public enum Destination {
        case sheet(ClientCertificateFeature)
        case serverTrust(AlertState<LoginCertificateFeature.Action.ServerTrust>)
    }

    @ObservableState
    public struct State: Equatable {
        var prompt: LoginFormFeature.CertificatePrompt?
        var inUse: ClientCertificateSummary?
        @Presents var destination: Destination.State?

        public init(
            prompt: LoginFormFeature.CertificatePrompt? = nil,
            inUse: ClientCertificateSummary? = nil,
            destination: Destination.State? = nil
        ) {
            self.prompt = prompt
            self.inUse = inUse
            self.destination = destination
        }
    }

    public enum Action: Equatable, Sendable {
        case buttonTapped
        case changeButtonTapped(ClientCertificateOrigin)
        case lookUpRequested(ClientCertificateOrigin?)
        case inUseLoaded(ClientCertificateSummary?)
        case destination(PresentationAction<Destination.Action>)
        case serverCertificateOffered(PresentedCertificate)
        case serverTrustSaved(Bool)
        case delegate(Delegate)

        public enum ServerTrust: Equatable, Sendable {
            case trustButtonTapped(PresentedCertificate)
        }

        public enum Delegate: Equatable, Sendable {
            case installed
            case serverTrusted
            case serverTrustFailed
        }
    }

    @Dependency(\.clientCertificateClient) var clientCertificateClient

    init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .buttonTapped:
                guard let prompt = state.prompt else { return .none }
                state.destination = .sheet(ClientCertificateFeature.State(origin: prompt.origin))
                return .none

            case let .changeButtonTapped(origin):
                state.destination = .sheet(ClientCertificateFeature.State(
                    origin: origin,
                    status: state.inUse.map(ClientCertificateFeature.Status.installed) ?? .loading
                ))
                return .none

            case let .lookUpRequested(origin):
                guard let origin else { return .cancel(id: CancelID.lookup) }
                return .run { [client = clientCertificateClient, shown = state.inUse] send in
                    let summary = await client.summary(origin)
                    if summary != shown {
                        await send(.inUseLoaded(summary))
                    }
                }
                .cancellable(id: CancelID.lookup, cancelInFlight: true)

            case let .inUseLoaded(summary):
                state.inUse = summary
                return .none

            case let .destination(.presented(.sheet(.delegate(.installed(summary))))):
                state.destination = nil
                state.prompt = nil
                state.inUse = summary
                return .send(.delegate(.installed))

            case .destination(.presented(.sheet(.delegate(.removed)))):
                state.inUse = nil
                return .none

            case let .serverCertificateOffered(certificate):
                guard state.destination == nil else { return .none }
                state.destination = .serverTrust(AlertState {
                    TextState(L10n.Login.trustCertificateTitle)
                } actions: {
                    ButtonState(action: .trustButtonTapped(certificate)) {
                        TextState(L10n.Login.trustCertificateButton)
                    }
                    ButtonState(role: .cancel) {
                        TextState(L10n.Common.cancel)
                    }
                } message: {
                    TextState(L10n.Login.trustCertificateMessage(certificate.subject, certificate.fingerprintLines))
                })
                return .none

            case let .destination(.presented(.serverTrust(.trustButtonTapped(certificate)))):
                return .run { [client = clientCertificateClient] send in
                    let isSaved = await (try? client.trustServer(certificate)) != nil
                    await send(.serverTrustSaved(isSaved))
                }

            case let .serverTrustSaved(isSaved):
                return .send(.delegate(isSaved ? .serverTrusted : .serverTrustFailed))

            case .destination, .delegate:
                return .none
            }
        }
        .ifLet(\.$destination, action: \.destination)
    }
}

extension LoginCertificateFeature.Destination.State: Equatable {}
extension LoginCertificateFeature.Destination.Action: Equatable, Sendable {}
