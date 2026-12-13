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

    @ObservableState
    public struct State: Equatable {
        public var prompt: LoginFormFeature.CertificatePrompt?
        public var inUse: ClientCertificateSummary?
        @Presents public var sheet: ClientCertificateFeature.State?
        @Presents public var serverTrust: AlertState<Action.ServerTrust>?

        public init(
            prompt: LoginFormFeature.CertificatePrompt? = nil,
            inUse: ClientCertificateSummary? = nil,
            sheet: ClientCertificateFeature.State? = nil
        ) {
            self.prompt = prompt
            self.inUse = inUse
            self.sheet = sheet
        }
    }

    public enum Action: Equatable, Sendable {
        case buttonTapped
        case changeButtonTapped(ClientCertificateOrigin)
        case lookUpRequested(ClientCertificateOrigin?)
        case inUseLoaded(ClientCertificateSummary?)
        case sheet(PresentationAction<ClientCertificateFeature.Action>)
        case serverCertificateOffered(PresentedCertificate)
        case serverTrust(PresentationAction<ServerTrust>)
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

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .buttonTapped:
                guard let prompt = state.prompt else { return .none }
                state.sheet = ClientCertificateFeature.State(origin: prompt.origin)
                return .none

            case let .changeButtonTapped(origin):
                state.sheet = ClientCertificateFeature.State(
                    origin: origin,
                    status: state.inUse.map(ClientCertificateFeature.Status.installed) ?? .loading
                )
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

            case let .sheet(.presented(.delegate(.installed(summary)))):
                state.sheet = nil
                state.prompt = nil
                state.inUse = summary
                return .send(.delegate(.installed))

            case .sheet(.presented(.delegate(.removed))):
                state.inUse = nil
                return .none

            case let .serverCertificateOffered(certificate):
                state.serverTrust = AlertState {
                    TextState(L10n.Login.trustCertificateTitle)
                } actions: {
                    ButtonState(action: .trustButtonTapped(certificate)) {
                        TextState(L10n.Login.trustCertificateButton)
                    }
                    ButtonState(role: .cancel) {
                        TextState(L10n.Common.cancel)
                    }
                } message: {
                    TextState(L10n.Login.trustCertificateMessage(certificate.subject, certificate.fingerprint))
                }
                return .none

            case let .serverTrust(.presented(.trustButtonTapped(certificate))):
                return .run { [client = clientCertificateClient] send in
                    let isSaved = await (try? client.trustServer(certificate)) != nil
                    await send(.serverTrustSaved(isSaved))
                }

            case let .serverTrustSaved(isSaved):
                return .send(.delegate(isSaved ? .serverTrusted : .serverTrustFailed))

            case .serverTrust, .sheet, .delegate:
                return .none
            }
        }
        .ifLet(\.$sheet, action: \.sheet) {
            ClientCertificateFeature()
        }
        .ifLet(\.$serverTrust, action: \.serverTrust)
    }
}
