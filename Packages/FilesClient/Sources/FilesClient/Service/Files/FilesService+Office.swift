import CoreModels
import Foundation

extension FilesService {
    private struct OfficeConfigBody: Encodable {
        let path: String
        let mode: OfficeEditorMode
        let theme: OfficeEditorTheme
    }

    private struct OfficeSessionBody: Encodable {
        let path: String
        let sessionId: String
    }

    private struct OfficeForceSaveBody: Encodable {
        let path: String
        let sessionId: String
        let reason: OfficeSaveReason
    }

    private enum OfficeConfigKey {
        static let documentServerURL = "documentServerUrl"
        static let config = "config"
        static let sessionID = "forceSaveSessionId"
    }

    func openOfficeDocument(
        serverURL: URL,
        path: String,
        mode: OfficeEditorMode,
        theme: OfficeEditorTheme
    ) async throws -> OfficeLaunch {
        let url = serverURL.appendingPathComponent(APIPath.onlyOfficeConfig)
        var request = Self.makeRequest(url: url, method: .post)
        request.setJSONContentType()
        request.httpBody = try Self.encode(OfficeConfigBody(path: path, mode: mode, theme: theme))
        let (data, response) = try await performSend(request)
        try Self.validateReportingMessage(data, response)
        return try Self.officeLaunch(from: data)
    }

    static func officeLaunch(from data: Data) throws -> OfficeLaunch {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let address = object[OfficeConfigKey.documentServerURL] as? String,
              let documentServerURL = URL(string: address),
              let scheme = documentServerURL.scheme?.lowercased(),
              OfficeLaunch.allowedSchemes.contains(scheme),
              documentServerURL.host() != nil,
              let config = object[OfficeConfigKey.config] as? [String: Any],
              let configData = try? JSONSerialization.data(withJSONObject: config)
        else {
            throw FilesClientError.decoding("ONLYOFFICE config is not usable")
        }
        return OfficeLaunch(
            documentServerURL: documentServerURL,
            config: configData,
            sessionID: object[OfficeConfigKey.sessionID] as? String
        )
    }

    func heartbeatOfficeSession(serverURL: URL, path: String, sessionID: String) async throws {
        try await postOffice(
            APIPath.onlyOfficeHeartbeat,
            serverURL: serverURL,
            body: OfficeSessionBody(
                path: path,
                sessionId: sessionID
            )
        )
    }

    func forceSaveOfficeDocument(
        serverURL: URL,
        path: String,
        sessionID: String,
        reason: OfficeSaveReason
    ) async throws {
        try await postOffice(
            APIPath.onlyOfficeForceSave,
            serverURL: serverURL,
            body: OfficeForceSaveBody(
                path: path,
                sessionId: sessionID,
                reason: reason
            )
        )
    }

    func endOfficeSession(serverURL: URL, path: String, sessionID: String) async throws {
        try await postOffice(
            APIPath.onlyOfficeSessionEnd,
            serverURL: serverURL,
            body: OfficeSessionBody(
                path: path,
                sessionId: sessionID
            )
        )
    }

    private func postOffice(_ route: String, serverURL: URL, body: some Encodable) async throws {
        let url = serverURL.appendingPathComponent(route)
        var request = Self.makeRequest(url: url, method: .post)
        request.setJSONContentType()
        request.httpBody = try Self.encode(body)
        let (data, response) = try await performSend(request)
        try Self.validateReportingMessage(data, response)
    }
}
