import CoreModels
import Dependencies
@testable import FilesClient
import Foundation
import NetworkClient
import Testing
import TestUtils

/// Favorites and share links through `FilesClient.live` against a stubbed `URLSession`. Nested in
/// `FilesClientLiveTests` so it inherits `.serialized`: every live client suite shares
/// `StubURLProtocol`'s statics.
extension FilesClientLiveTests {
    struct FilesClientFavoritesAndSharesTests: FilesClientLiveHarness {
        func updateBody(_ request: UpdateShareRequest) async throws -> [String: Any] {
            try stub(statusCode: 200, body: FilesClientFixture.shareFull.data())
            StubURLProtocol.capturedRequest = nil
            _ = try await makeClient().updateShareLink(serverURL, "s1", request)
            let request = try #require(StubURLProtocol.capturedRequest)
            #expect(request.httpMethod == HTTPMethod.put.rawValue)
            #expect(request.url?.absoluteString == "\(TestHost.exampleURLString)/api/shares/s1")
            let data = try #require(StubURLProtocol.capturedRequestBody)
            return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        }

        @Test
        func addFavoriteSendsThePathInThePOSTBodyAndDecodesTheCreatedFavorite() async throws {
            let favoriteJSON = try FilesClientFixture.favoriteStar.data()
            stub(statusCode: 200, body: favoriteJSON)
            StubURLProtocol.capturedRequest = nil
            let favorite = try await makeClient().addFavorite(serverURL, SampleName.photos)
            #expect(favorite.path == SampleName.photos)
            let request = try #require(StubURLProtocol.capturedRequest)
            #expect(request.httpMethod == HTTPMethod.post.rawValue)
            let body = try #require(StubURLProtocol.capturedRequestBody)
            let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: String])
            #expect(json["path"] == SampleName.photos)
        }

        @Test
        func removeFavoriteSendsThePathInTheDELETEBody() async throws {
            try stub(statusCode: 200, body: FilesClientFixture.commonEmptyArray.data())
            StubURLProtocol.capturedRequest = nil
            try await makeClient().removeFavorite(serverURL, SampleName.photos)
            let request = try #require(StubURLProtocol.capturedRequest)
            #expect(request.httpMethod == HTTPMethod.delete.rawValue)
            let body = try #require(StubURLProtocol.capturedRequestBody)
            let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: String])
            #expect(json["path"] == SampleName.photos)
        }

        @Test("A share of a kind this version does not know leaves the others in the list")
        func anUnknownKindOfShareHidesOnlyItself() async throws {
            var list = try #require(
                try JSONSerialization.jsonObject(with: FilesClientFixture.shareListTwo.data()) as? [String: Any]
            )
            var rows = try #require(list["shares"] as? [[String: Any]])
            rows[0]["sharingType"] = "group"
            list["shares"] = rows
            try stub(statusCode: 200, body: JSONSerialization.data(withJSONObject: list))

            let shares = try await makeClient().mySharedLinks(serverURL)

            #expect(shares.map(\.id) == [rows[1]["id"] as? String])
        }

        @Test
        func updateShareLinkOmitsThePasswordKeyWhenKeeping() async throws {
            let body = try await updateBody(UpdateShareRequest(
                label: "New",
                accessMode: .readonly,
                target: .anyone,
                password: .keep
            ))
            #expect(body["password"] == nil)
            #expect(body["label"] as? String == "New")
            #expect(body["accessMode"] as? String == "readonly")
            #expect(body["userIds"] == nil)
        }

        @Test
        func updateShareLinkWritesNullForAClearedLabelAndExpiry() async throws {
            let cleared = try await updateBody(UpdateShareRequest(userIds: ["u2"]))
            let expiring = try await updateBody(UpdateShareRequest(expiresAt: MockDate.date.addingTimeInterval(0.75)))

            #expect(Set(cleared.keys) == ["label", "accessMode", "sharingType", "expiresAt"])
            #expect(cleared["label"] is NSNull)
            #expect(cleared["expiresAt"] is NSNull)
            #expect(expiring["expiresAt"] as? String == "2023-11-14T22:13:20Z")
        }

        @Test
        func updateShareLinkSendsNullToRemoveThePassword() async throws {
            let body = try await updateBody(UpdateShareRequest(password: .remove))
            #expect(body["password"] is NSNull)
        }

        @Test
        func updateShareLinkSendsTheStringToChangeThePassword() async throws {
            let body = try await updateBody(UpdateShareRequest(password: .set(TestAccount.password)))
            #expect(body["password"] as? String == TestAccount.password)
        }

        @Test
        func updateShareLinkIncludesUserIdsOnlyForAUsersShare() async throws {
            let body = try await updateBody(UpdateShareRequest(target: .users, userIds: ["u2", "u3"], password: .keep))
            #expect(body["userIds"] as? [String] == ["u2", "u3"])
            #expect(body["sharingType"] as? String == "users")
        }

        @Test
        func updateShareLinkSendsEveryPermissionOnlyWhenGiven() async throws {
            let plain = try await updateBody(UpdateShareRequest())
            let custom = try await updateBody(UpdateShareRequest(
                accessMode: .readwrite,
                permissions: SharePermissions(canDelete: false, showsVersions: true)
            ))

            #expect(plain["allowDownload"] == nil)
            #expect(custom["accessMode"] as? String == ShareAccessMode.readwrite.rawValue)
            #expect(custom["allowDelete"] as? Bool == false)
            #expect(custom["allowUpload"] as? Bool == true)
            #expect(custom["versionsVisible"] as? Bool == true)
            #expect(custom["versionsDownload"] as? Bool == false)
        }

        @Test
        func resolveShareLinkHitsTheInfoEndpointAndDecodes() async throws {
            try stub(statusCode: 200, body: FilesClientFixture.shareInfoQ3Report.data())
            StubURLProtocol.capturedRequest = nil

            let info = try await makeClient().resolveShareLink(serverURL, TestValue.linkToken)

            #expect(info.label == TestFolder.q3Report)
            #expect(info.isDirectory)
            #expect(info.sharingType == .anyone)
            let request = try #require(StubURLProtocol.capturedRequest)
            #expect(request.url?.path == "/api/share/AbC123xyz0/info")
            #expect(request.httpMethod == HTTPMethod.get.rawValue)
        }
    }
}
