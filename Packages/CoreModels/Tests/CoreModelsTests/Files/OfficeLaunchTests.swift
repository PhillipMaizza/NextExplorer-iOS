import CoreModels
import Foundation
import Testing
import TestUtils

private let host = TestHost.server
private let https = TestHost.serverURLString
private let http = "http://\(TestHost.server)"

struct OfficeLaunchTests {
    struct OriginCase: Sendable, CustomTestStringConvertible {
        let server: String
        let url: String
        let matches: Bool

        var testDescription: String {
            "\(server) vs \(url)"
        }
    }

    @Test(
        "Only addresses on the document server's own origin count as the editor, default ports included",
        arguments: [
            OriginCase(server: https, url: "\(https)/web", matches: true),
            OriginCase(server: "\(https):443", url: "\(https)/web", matches: true),
            OriginCase(server: https, url: "\(https):443/web", matches: true),
            OriginCase(server: "\(http):80", url: "\(http)/web", matches: true),
            OriginCase(server: https, url: "https://\(host.uppercased())/web", matches: true),
            OriginCase(server: https, url: "https://\(TestHost.serverWithPort)/web", matches: false),
            OriginCase(server: https, url: "\(http)/web", matches: false),
            OriginCase(server: https, url: TestHost.exampleURLString, matches: false),
            OriginCase(server: https, url: "about:blank", matches: false),
        ]
    )
    func documentServerOrigin(_ origin: OriginCase) throws {
        let launch = try OfficeLaunch(
            documentServerURL: #require(URL(string: origin.server)),
            config: Data(),
            sessionID: nil
        )
        #expect(launch.isDocumentServer(URL(string: origin.url)) == origin.matches)
    }

    @Test("No address is never the editor")
    func nilIsNotDocumentServer() throws {
        let launch = try OfficeLaunch(
            documentServerURL: #require(URL(string: https)),
            config: Data(),
            sessionID: nil
        )
        #expect(!launch.isDocumentServer(nil))
    }
}
