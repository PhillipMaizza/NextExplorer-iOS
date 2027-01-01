@testable import CoreModels
import Foundation
import Testing
import TestUtils

@Suite("User decoding")
struct UserDecodingTests {
    @Test("decodes with email and admin role")
    func decodesFullUser() throws {
        let user = try CoreModelsFixture.userAdminWithEmail.decode(User.self)
        #expect(user.id == "1")
        #expect(user.username == TestAccount.username)
        #expect(user.email == TestUser.shortEmail)
        #expect(user.isAdmin == true)
    }

    @Test("edge case: nil email and missing roles default to non-admin")
    func decodesMissingEmailAndRoles() throws {
        let user = try CoreModelsFixture.userGuestMissingEmailAndRoles.decode(User.self)
        #expect(user.email == nil)
        #expect(user.isAdmin == false)
        #expect(user.roles == [])
    }

    @Test("edge case: a non-admin role list does not grant admin")
    func nonAdminRoleIsNotAdmin() throws {
        let user = try CoreModelsFixture.userNonAdminRole.decode(User.self)
        #expect(user.isAdmin == false)
    }

    @Test("edge case: an integer id decodes as a string")
    func integerIDDecodesAsString() throws {
        let user = try CoreModelsFixture.userIntegerId.decode(User.self)
        #expect(user.id == "42")
    }

    @Test("regression: ISO-string createdAt/updatedAt decode through a plain decoder (login response)")
    func isoTimestampsDoNotBreakAPlainDecode() throws {
        let user = try CoreModelsFixture.userLoginResponseIsoTimestamps.decode(User.self)
        #expect(user.username == TestAccount.username)
        #expect(user.isEmailVerified == true)
        #expect(user.createdAt != nil)
        #expect(user.updatedAt != nil)
    }

    @Test("admin list: a lock and a second factor decode, and a login response has neither")
    func adminListCarriesLockAndTwoFactor() throws {
        let user = try CoreModelsFixture.userAdminListLockedTwoFactor.decode(User.self)
        #expect(user.isLocked)
        #expect(user.lockedUntil == ServerTimestamp.date(from: "2027-01-15T10:30:00.000Z"))
        #expect(user.isTwoFactorEnabled)

        let plain = try CoreModelsFixture.userAdminWithEmail.decode(User.self)
        #expect(!plain.isLocked)
        #expect(!plain.isTwoFactorEnabled)
    }

    @Test("afterReset drops only what the reset clears")
    func afterResetClearsOnlyTheMatchingState() throws {
        let user = try CoreModelsFixture.userAdminListLockedTwoFactor.decode(User.self)

        let unlocked = user.afterReset(.lock)
        #expect(!unlocked.isLocked)
        #expect(unlocked.isTwoFactorEnabled)

        let withoutSecondFactor = user.afterReset(.twoFactor)
        #expect(withoutSecondFactor.isLocked)
        #expect(!withoutSecondFactor.isTwoFactorEnabled)

        #expect(user.afterReset(.passkeys) == user)
    }

    @Test("edge case: an unparseable timestamp degrades to nil rather than throwing")
    func garbageTimestampDegradesToNil() throws {
        let user = try CoreModelsFixture.userGarbageTimestamp.decode(User.self)
        #expect(user.createdAt == nil)
    }

    @Test("edge case: a null or missing username degrades to empty, never throws")
    func nullUsernameDoesNotBreakTheDecode() throws {
        let nullUsername = try CoreModelsFixture.userNullUsername.decode(User.self)
        #expect(nullUsername.username == "")
        let missingUsername = try CoreModelsFixture.userMissingUsername.decode(User.self)
        #expect(missingUsername.username == "")
    }

    @Test("decodes the admin list shape with authMethods")
    func decodesAuthMethods() throws {
        let user = try CoreModelsFixture.userAdminWithAuthMethods.decode(User.self)
        #expect(user.hasLocalPassword)
        #expect(user.oidcMethods.first?.provider == "Authentik")
    }
}
