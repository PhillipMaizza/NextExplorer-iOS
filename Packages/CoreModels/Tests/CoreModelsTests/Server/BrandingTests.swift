@testable import CoreModels
import Foundation
import Testing
import TestUtils

@Suite("Branding")
struct BrandingTests {
    private let serverURL = TestHost.serverURL

    @Test("decodes a full branding object")
    func decodesFullObject() throws {
        let branding = try CoreModelsFixture.brandingFullObject.decode(Branding.self)
        #expect(branding.appName == TestFolder.rivendell)
        #expect(branding.appLogoUrl == Constants.customLogoPath)
    }

    @Test("missing keys fall back to the server's own defaults")
    func missingKeysUseDefaults() throws {
        let branding = try CoreModelsFixture.emptyObject.decode(Branding.self)
        #expect(branding.appName == "Explorer")
        #expect(branding.appLogoUrl == "/logo.svg")
        #expect(branding.hasCustomLogo == false)
    }

    @Test("the packaged default logo resolves to no URL")
    func defaultLogoHasNoResolvedURL() {
        let branding = Branding()
        #expect(branding.resolvedLogoURL(serverURL: serverURL) == nil)
    }

    @Test("a server-relative custom logo resolves against the server URL")
    func relativeCustomLogoResolves() {
        let branding = Branding(appName: "X", appLogoUrl: Constants.customLogoPath)
        #expect(branding.hasCustomLogo)
        #expect(branding.resolvedLogoURL(serverURL: serverURL)?.absoluteString
            == "\(TestHost.serverURLString)/static/logos/custom-logo.png")
    }

    @Test("an absolute custom logo URL is used as is")
    func absoluteCustomLogoIsUsedVerbatim() {
        let branding = Branding(appName: "X", appLogoUrl: Constants.remoteLogoURLString)
        #expect(branding.resolvedLogoURL(serverURL: serverURL)?.absoluteString
            == Constants.remoteLogoURLString)
    }

    @Test("a logo URL that is not http or https resolves to nothing", arguments: [
        Constants.fileLogoURLString,
        Constants.dataLogoURLString,
    ])
    func nonWebLogoIsRefused(value: String) {
        let branding = Branding(appName: "X", appLogoUrl: value)
        #expect(branding.resolvedLogoURL(serverURL: serverURL) == nil)
    }
}

private enum Constants {
    static let customLogoPath = "/static/logos/custom-logo.png"
    static let remoteLogoURLString = "https://cdn.example.net/logo.png"
    static let fileLogoURLString = "file:///etc/hosts"
    static let dataLogoURLString = "data:image/png;base64,AAAA"
}
