@testable import CoreModels
import Foundation
import Testing
import TestUtils

struct SystemSettingsTests {
    @Test
    func decodesTheFullAdminShape() throws {
        let json = try CoreModelsFixture.systemSettingsFullAdminShape.data()

        let settings = try JSONDecoder().decode(SystemSettings.self, from: json)

        #expect(settings.thumbnails?.isEnabled == false)
        #expect(settings.thumbnails?.size == 512)
        #expect(settings.thumbnails?.quality == 90)
        #expect(settings.thumbnails?.concurrency == 4)
        #expect(settings.accessRules.count == 2)
        #expect(settings.accessRules[0].permission == .readOnly)
        #expect(settings.accessRules[0].isRecursive)
        #expect(settings.accessRules[1].permission == .hidden)
        #expect(!settings.accessRules[1].isRecursive)
    }

    @Test
    func aNonAdminShapeHasNoThumbnailsOrRules() throws {
        let json = try CoreModelsFixture.systemSettingsNonAdminShape.data()

        let settings = try JSONDecoder().decode(SystemSettings.self, from: json)
        #expect(settings.thumbnails == nil)
        #expect(settings.accessRules.isEmpty)
    }

    @Test
    func thumbnailSettingsFillsMissingKeysFromServerDefaults() throws {
        let settings = try CoreModelsFixture.emptyObject.decode(ThumbnailSettings.self)
        #expect(settings.isEnabled)
        #expect(settings.size == 200)
        #expect(settings.quality == 70)
        #expect(settings.concurrency == 10)
    }

    @Test
    func accessRulePermissionRawValuesMatchTheServer() {
        #expect(AccessRule.Permission.readWrite.rawValue == "rw")
        #expect(AccessRule.Permission.readOnly.rawValue == "ro")
        #expect(AccessRule.Permission.hidden.rawValue == "hidden")
    }

    @Test
    func accessRuleRoundTripsThroughCodableWithServerKeys() throws {
        let rule = AccessRule(id: "r1", path: "a/b", isRecursive: true, permission: .readOnly)
        let data = try JSONEncoder().encode(rule)
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(object["recursive"] as? Bool == true)
        #expect(object["permissions"] as? String == "ro")

        let decoded = try JSONDecoder().decode(AccessRule.self, from: data)
        #expect(decoded == rule)
    }

    @Test("A rule keeps whether it holds administrators, until its permission changes", arguments: [true, false])
    func accessRuleKeepsWhomItHolds(appliesToAdmins: Bool) throws {
        let stored = AccessRule(id: "r1", path: "a/b", isRecursive: true, permission: .readOnly)
        var object = try #require(
            try JSONSerialization.jsonObject(with: JSONEncoder().encode(stored)) as? [String: Any]
        )
        object["appliesToAdmins"] = appliesToAdmins

        var rule = try JSONDecoder().decode(AccessRule.self, from: JSONSerialization.data(withJSONObject: object))
        rule.path = "a/c"
        rule.permission = .readOnly
        #expect(try sentAppliesToAdmins(rule) == appliesToAdmins)

        rule.permission = .hidden
        #expect(try sentAppliesToAdmins(rule) == nil)

        rule.permission = .readOnly
        #expect(try sentAppliesToAdmins(rule) == appliesToAdmins)
    }

    private func sentAppliesToAdmins(_ rule: AccessRule) throws -> Bool? {
        let sent = try JSONSerialization.jsonObject(with: JSONEncoder().encode(rule)) as? [String: Any]
        return sent?["appliesToAdmins"] as? Bool
    }
}
