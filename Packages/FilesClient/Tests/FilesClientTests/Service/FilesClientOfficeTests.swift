import CoreModels
@testable import FilesClient
import Foundation
import NetworkClient
import Testing
import TestUtils

extension FilesClientLiveTests {
    struct FilesClientOfficeTests: FilesClientLiveHarness {
        @Test("Opening sends the path, mode and theme, and keeps the signed config whole")
        func openSendsModeAndThemeAndKeepsConfig() async throws {
            try prepare(statusCode: 200, fixture: .onlyOfficeConfigEdit)

            let launch = try await makeClient().openOfficeDocument(serverURL, Constants.path, .edit, .dark)

            try expectRequest(.post, "/api/onlyoffice/config")
            try expectJSONBody(["path": Constants.path, "mode": "edit", "theme": "dark"])
            #expect(launch.documentServerURL == URL(string: TestHost.office))
            #expect(launch.sessionID == TestSession.firstID)
            #expect(launch.canEdit)
            let config = try #require(try JSONSerialization.jsonObject(with: launch.config) as? [String: Any])
            #expect(config["token"] as? String == "signed.config.token")
        }

        @Test("A view only answer has no session")
        func viewHasNoSession() async throws {
            try prepare(statusCode: 200, fixture: .onlyOfficeConfigView)

            let launch = try await makeClient().openOfficeDocument(serverURL, Constants.path, .edit, .light)

            #expect(launch.sessionID == nil)
            #expect(!launch.canEdit)
        }

        @Test("A Document Server address that is not http or https is refused")
        func refusesOtherSchemes() async throws {
            try prepare(statusCode: 200, fixture: .onlyOfficeConfigScriptScheme)

            let error = await #expect(throws: FilesClientError.self) {
                _ = try await makeClient().openOfficeDocument(serverURL, Constants.path, .edit, .light)
            }
            #expect(error?.isDecoding == true)
        }

        @Test("Heartbeat, force save and session end name the path and the session")
        func sessionCallsSendPathAndSession() async throws {
            let client = makeClient()

            prepareEmpty(statusCode: 200)
            try await client.heartbeatOfficeSession(serverURL, Constants.path, TestSession.firstID)
            try expectRequest(.post, "/api/onlyoffice/session-heartbeat")
            try expectJSONBody(["path": Constants.path, "sessionId": TestSession.firstID])

            prepareEmpty(statusCode: 202)
            try await client.forceSaveOfficeDocument(serverURL, Constants.path, TestSession.firstID, .close)
            try expectRequest(.post, "/api/onlyoffice/force-save")
            try expectJSONBody(["path": Constants.path, "sessionId": TestSession.firstID, "reason": "close"])

            prepareEmpty(statusCode: 200)
            try await client.endOfficeSession(serverURL, Constants.path, TestSession.firstID)
            try expectRequest(.post, "/api/onlyoffice/session-end")
            try expectJSONBody(["path": Constants.path, "sessionId": TestSession.firstID])
        }
    }
}

private enum Constants {
    static let path = "Files/Documents/letter.docx"
}
