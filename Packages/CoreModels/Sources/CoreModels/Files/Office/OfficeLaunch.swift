import Foundation

public enum OfficeEditorMode: String, Sendable, Equatable, Encodable {
    case edit
    case view
}

public enum OfficeEditorTheme: String, Sendable, Equatable, Encodable {
    case light
    case dark
}

public enum OfficeSaveReason: String, Sendable, Equatable, Encodable {
    case auto
    case close
}

public struct OfficeLaunch: Equatable, Sendable {
    public let documentServerURL: URL
    public let config: Data
    public let sessionID: String?

    public init(documentServerURL: URL, config: Data, sessionID: String?) {
        self.documentServerURL = documentServerURL
        self.config = config
        self.sessionID = sessionID
    }

    public var canEdit: Bool {
        sessionID != nil
    }

    public var origin: URL? {
        var components = URLComponents()
        components.scheme = documentServerURL.scheme
        components.host = documentServerURL.host()
        components.port = documentServerURL.port
        return components.url
    }

    public func isDocumentServer(_ url: URL?) -> Bool {
        guard let url,
              let scheme = Scheme(url),
              scheme == Scheme(documentServerURL),
              let host = url.host()?.lowercased(),
              host == documentServerURL.host()?.lowercased()
        else { return false }
        return (url.port ?? scheme.defaultPort) == (documentServerURL.port ?? scheme.defaultPort)
    }

    public var apiScriptURL: URL {
        documentServerURL.appending(path: Self.apiScriptPath)
    }

    public static let apiScriptPath = "web-apps/apps/api/documents/api.js"
    public static let allowedSchemes = Set(Scheme.allCases.map(\.rawValue))

    enum Scheme: String, CaseIterable {
        case http
        case https

        init?(_ url: URL) {
            self.init(rawValue: url.scheme?.lowercased() ?? "")
        }

        var defaultPort: Int {
            switch self {
            case .http:
                80
            case .https:
                443
            }
        }
    }
}
