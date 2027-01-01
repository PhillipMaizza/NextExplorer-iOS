import AuthClient
import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import Foundation
import Localization
import NetworkClient
import NXTFoundation

extension LoginFormFeature {
    func lookUpCertificateInUse(_ state: State) -> Effect<Action> {
        .send(.certificate(.lookUpRequested(Self.origin(scheme: state.scheme, host: state.host))))
    }

    static func offerCertificate(for error: AuthClientError) -> Effect<Action> {
        guard case let .untrustedServerCertificate(certificate) = error else { return .none }
        return .send(.certificate(.serverCertificateOffered(certificate)))
    }

    static func certificatePrompt(for error: AuthClientError, scheme: URLScheme, host: String) -> CertificatePrompt? {
        let kind: CertificatePrompt.Kind
        switch error {
        case .clientCertificateRequired: kind = .missing
        case .clientCertificateRejected: kind = .rejected
        default: return nil
        }
        return origin(scheme: scheme, host: host).map { CertificatePrompt(origin: $0, kind: kind) }
    }

    static func origin(scheme: URLScheme, host: String) -> ClientCertificateOrigin? {
        normalizedURL(scheme: scheme, host: host).flatMap { ClientCertificateOrigin(url: $0) }
    }

    static func cancelInFlightWork() -> Effect<Action> {
        .merge(CancelID.allCases.map { .cancel(id: $0) })
    }

    func fetchBranding(_ state: State) -> Effect<Action> {
        guard let url = Self.normalizedURL(scheme: state.scheme, host: state.host) else { return .none }
        let authClient = authClient
        return .run { send in
            guard let branding = try? await authClient.fetchBranding(url), branding.isCustomized else { return }
            await send(.brandingLoaded(branding))
        }
        .cancellable(id: CancelID.branding, cancelInFlight: true)
    }

    func fetchLogo(_ branding: Branding, _ state: State) -> Effect<Action> {
        guard let serverURL = state.serverURL, let logoURL = branding.resolvedLogoURL(serverURL: serverURL) else {
            return .none
        }
        let authClient = authClient
        return .run { send in
            guard let imageData = try? await authClient.fetchLogo(logoURL) else { return }
            await send(.logoLoaded(imageData))
        }
        .cancellable(id: CancelID.logoFetch, cancelInFlight: true)
    }

    func focusAfterPageSettles(_ action: Action) -> Effect<Action> {
        Self.afterPageSettles(action, clock: clock, motionSpeed: motionSpeed)
            .cancellable(id: CancelID.focusDelay, cancelInFlight: true)
    }

    static func afterPageSettles<PageAction: Sendable>(
        _ action: PageAction,
        clock: any Clock<Duration>,
        motionSpeed: @escaping @Sendable () async -> Double
    ) -> Effect<PageAction> {
        .run { send in
            try await clock.waitForStep(LoginFormConstants.pageSettleDelay, speed: motionSpeed)
            await send(action)
        }
    }

    static func scheduleRevert(
        _ clock: any Clock<Duration>,
        sending action: Action,
        id: CancelID
    ) -> Effect<Action> {
        afterFailureDisplay(action, clock: clock).cancellable(id: id, cancelInFlight: true)
    }

    static func afterFailureDisplay<FailureAction: Sendable>(
        _ action: FailureAction,
        clock: any Clock<Duration>
    ) -> Effect<FailureAction> {
        .run { send in
            try await clock.sleep(for: LoginFormConstants.failureDisplayDuration)
            await send(action)
        }
    }

    static func resultAfterMinimumSpinner<Value: Sendable>(
        clock: any Clock<Duration>,
        _ operation: @escaping @Sendable () async throws -> Value
    ) async -> Result<Value, AuthClientError> {
        async let result = Self.result(operation)
        try? await clock.sleep(for: LoginFormConstants.minimumSpinnerDuration)
        return await result
    }

    static func scheduleRevertToIdle(_ clock: any Clock<Duration>) -> Effect<Action> {
        scheduleRevert(clock, sending: .revertToIdle, id: .failureRevert)
    }

    static func scheduleSubmitRevert(_ clock: any Clock<Duration>) -> Effect<Action> {
        scheduleRevert(clock, sending: .revertSubmitToIdle, id: .submitRevert)
    }

    static let schemePrefixes = ["https://", "http://"]

    static func strippingSchemePrefix(_ host: String) -> String {
        let trimmed = host.trimmingCharacters(in: .whitespaces)
        for prefix in Self.schemePrefixes where trimmed.lowercased().hasPrefix(prefix) {
            let address = trimmed.dropFirst(prefix.count)
            return String(address.hasSuffix("/") ? address.dropLast() : address)
        }
        return host
    }

    private static func authority(of host: String) -> String? {
        var text = host.trimmed
        guard (1 ... LoginFormConstants.maxHostInputLength).contains(text.count) else { return nil }

        for prefix in Self.schemePrefixes where text.lowercased().hasPrefix(prefix) {
            text.removeFirst(prefix.count)
            break
        }
        if let cut = text.firstIndex(where: { $0 == "/" || $0 == "?" || $0 == "#" }) {
            text = String(text[..<cut])
        }
        if let at = text.lastIndex(of: "@") {
            text = String(text[text.index(after: at)...])
        }
        return text.isEmpty ? nil : text
    }

    private static func splitHostAndPort(_ text: String) -> (host: String, port: Substring?)? {
        if text.hasPrefix("[") {
            guard let close = text.firstIndex(of: "]") else { return nil }
            let host = String(text[text.index(after: text.startIndex) ..< close])
            let rest = text[text.index(after: close)...]
            if rest.isEmpty {
                return (host, nil)
            }
            return rest.hasPrefix(":") ? (host, rest.dropFirst()) : nil
        }
        guard let colon = text.firstIndex(of: ":") else { return (text, nil) }
        let after = text[text.index(after: colon)...]
        return after.contains(":") ? nil : (String(text[..<colon]), after)
    }

    static func normalizedURL(scheme: URLScheme, host: String) -> URL? {
        guard let text = authority(of: host), let parts = splitHostAndPort(text) else { return nil }
        let port = parts.port.flatMap { Int($0) }
        if parts.port != nil {
            guard let port, (1 ... 65535).contains(port) else { return nil }
        }
        guard isValidHost(parts.host) else { return nil }

        var components = URLComponents()
        components.scheme = scheme.rawValue
        components.host = parts.host.contains(":") ? "[\(parts.host)]" : parts.host
        components.port = port
        return components.url
    }

    static func hostText(_ host: String, port: Int?) -> String? {
        guard let url = normalizedURL(scheme: .https, host: host),
              let name = url.host(percentEncoded: false), !name.isEmpty
        else { return nil }
        let bare = name.contains(":") ? "[\(name.trimmingCharacters(in: CharacterSet(charactersIn: "[]")))]" : name
        guard let port else { return bare }
        return "\(bare):\(port)"
    }

    static func isValidHost(_ host: String) -> Bool {
        guard !host.isEmpty else { return false }
        if host.contains(":") {
            return host.range(of: #"^[0-9A-Fa-f:.]+$"#, options: .regularExpression) != nil
                && host.count { $0 == ":" } >= 2
        }
        return host.range(
            of: #"^(?=.{1,253}$)([A-Za-z0-9_](?:[A-Za-z0-9_-]{0,61}[A-Za-z0-9_])?)(\.[A-Za-z0-9_](?:[A-Za-z0-9_-]{0,61}[A-Za-z0-9_])?)*$"#,
            options: .regularExpression
        ) != nil
    }

    func handOff(_ clock: any Clock<Duration>, _ user: User, _ url: URL, id: CancelID) -> Effect<Action> {
        Self.after(clock, LoginFormConstants.successDisplayDuration, send: .delegate(.authenticated(user, url)), id: id)
    }

    static func after(
        _ clock: any Clock<Duration>,
        _ delay: Duration,
        send action: Action,
        id: CancelID
    ) -> Effect<Action> {
        .run { send in
            try await clock.sleep(for: delay)
            await send(action)
        }
        .cancellable(id: id, cancelInFlight: true)
    }

    static func result<T>(_ operation: () async throws -> T) async -> Result<T, AuthClientError> {
        do {
            return try await .success(operation())
        } catch {
            return .failure(mapError(error))
        }
    }

    static func mapError(_ error: any Error) -> AuthClientError {
        (error as? AuthClientError) ?? .network(String(describing: error))
    }

    static func message(for error: AuthClientError, on page: Page) -> String {
        switch error {
        case .invalidCredentials: L10n.Login.errorInvalidCredentials
        case .sessionExpired: L10n.Login.errorSessionExpired
        case .sessionCookieMissing, .secondFactorRequired: L10n.Login.errorIncomplete
        case .network: page == .server ? L10n.Login.errorUnreachable : L10n.Error.offline
        case .decoding: page == .server ? L10n.Login.errorUnexpectedResponse : L10n.Error.decoding
        case .keychain: L10n.Login.errorKeychain
        case .accountNameInUse: L10n.Login.errorAccountNameInUse
        case let .server(statusCode): L10n.Login.errorServer(statusCode)
        case .noAuthMethodsEnabled: L10n.Login.errorNoAuthMethods
        case .rateLimited: L10n.Login.errorRateLimited
        case .clientCertificateRequired: L10n.Login.errorClientCertificateRequired
        case .clientCertificateRejected: L10n.Login.errorClientCertificateRejected
        case .untrustedServerCertificate: L10n.Login.errorServerCertificateNotTrusted
        case .serverCertificateChanged: L10n.Login.errorServerCertificateChanged
        case .invalidCode: L10n.Login.errorInvalidCode
        case .secondFactorExpired: L10n.Login.errorSecondFactorExpired
        case .oidcCancelled, .oidcFailed: L10n.Login.errorSso
        }
    }
}
