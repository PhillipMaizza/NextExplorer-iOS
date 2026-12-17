import CoreModels
@testable import FilesShareLinks
import Foundation
import Localization
import Testing
import TestUtils

struct ShareLinkDisplayTests {
    private enum Constants {
        static let token = TestValue.linkToken
    }

    private func share(
        sourcePath: String? = nil,
        isDirectory: Bool = false,
        sharingType: ShareTarget = .anyone,
        hasPassword: Bool = false,
        canDownload: Bool = true
    ) -> Share {
        Share(
            id: "s1", shareToken: Constants.token, ownerId: "u1", sourcePath: sourcePath, isDirectory: isDirectory,
            accessMode: .readonly, sharingType: sharingType, hasPassword: hasPassword,
            permissions: SharePermissions(canDownload: canDownload),
            createdAt: MockDate.date, updatedAt: MockDate.date
        )
    }

    struct OriginCase: Sendable {
        let server: String
        let expectedOrigin: String
    }

    nonisolated static let origins = [
        OriginCase(server: TestHost.serverURLString, expectedOrigin: TestHost.serverURLString),
        OriginCase(server: TestHost.serverWithPortURLString, expectedOrigin: TestHost.serverWithPortURLString),
        OriginCase(server: "http://\(TestHost.server)/nextcloud/sub?x=1", expectedOrigin: "http://\(TestHost.server)"),
    ]

    @Test(arguments: origins)
    func theShareLinkIsBuiltOnTheServersOriginOnly(_ testCase: OriginCase) throws {
        let serverURL = try #require(URL(string: testCase.server))

        #expect(share().shareLink(serverURL: serverURL) == "\(testCase.expectedOrigin)/share/\(Constants.token)")
    }

    @Test
    func aServerAddressWithoutAHostIsUsedAsWritten() throws {
        let serverURL = try #require(URL(string: TestHost.server))

        #expect(share().shareLink(serverURL: serverURL) == "\(TestHost.server)/share/\(Constants.token)")
    }

    struct ModeCase: Sendable {
        let mode: DirectLinkMode
        let expectedSuffix: String
    }

    nonisolated static let modes = [
        ModeCase(mode: .auto, expectedSuffix: ""),
        ModeCase(mode: .inline, expectedSuffix: "?mode=inline"),
        ModeCase(mode: .raw, expectedSuffix: "?mode=raw"),
        ModeCase(mode: .download, expectedSuffix: "?mode=download"),
    ]

    @Test(arguments: modes)
    func theDirectLinkOnlyCarriesAModeQueryWhenTheModeIsNotAuto(_ testCase: ModeCase) {
        #expect(
            share().directLink(serverURL: TestHost.serverURL, mode: testCase.mode)
                == "\(TestHost.serverURLString)/api/share/\(Constants.token)/file\(testCase.expectedSuffix)"
        )
    }

    @Test
    func aPublicFileOffersEveryDirectLinkAndAFolderOnlyItsZip() {
        #expect(share().directLinkChoices == [.openInBrowser, .download, .raw])
        #expect(share().directLinkChoices.map(\.mode) == [.auto, .download, .raw])
        #expect(share(isDirectory: true).directLinkChoices == [.zip])
    }

    @Test
    func aPasswordOrSpecificPeopleKeepTheDirectLink() {
        #expect(share(hasPassword: true).directLinkChoices == [.openInBrowser, .download, .raw])
        #expect(share(sharingType: .users).directLinkChoices == [.openInBrowser, .download, .raw])
    }

    @Test
    func aShareWithoutDownloadOffersNoDirectLink() {
        #expect(share(canDownload: false).directLinkChoices.isEmpty)
        #expect(share(isDirectory: true, canDownload: false).directLinkChoices.isEmpty)
    }

    @Test
    func theItemNameAndLocationIgnoreSlashesAroundTheSharedPath() {
        let nested = share(sourcePath: "/Company/Policies/Handbook.pdf/")
        let atRoot = share(sourcePath: "/Handbook.pdf")

        #expect(nested.itemName == "Handbook.pdf")
        #expect(nested.itemLocation == "Company/Policies")
        #expect(atRoot.itemName == "Handbook.pdf")
        #expect(atRoot.itemLocation.isEmpty)
    }

    @Test
    func theExpiryTileNeedsADetailLineOnlyWhenTheLinkExpires() {
        let open = share()
        #expect(open.expiryDetailText(now: MockDate.date) == nil)
        #expect(open.expiryDateText == L10n.Common.never)

        let expiring = Share(
            id: "s2", shareToken: Constants.token, ownerId: "u1", sourcePath: nil, isDirectory: false,
            accessMode: .readonly, sharingType: .anyone, hasPassword: false,
            permissions: SharePermissions(canDownload: true),
            expiresAt: MockDate.date.addingTimeInterval(604_800),
            createdAt: MockDate.date, updatedAt: MockDate.date
        )
        #expect(expiring.expiryDetailText(now: MockDate.date)?.contains(", ") == true)
        #expect(expiring.expiryDateText != L10n.Common.never)
    }
}
