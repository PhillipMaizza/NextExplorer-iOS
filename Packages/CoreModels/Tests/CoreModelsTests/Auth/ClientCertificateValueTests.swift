@testable import CoreModels
import Foundation
import Testing
import TestUtils

struct ClientCertificateValueTests {
    @Test("Expiry: valid, a warning in the last two weeks, then expired")
    func expiry() {
        let now = MockDate.date.addingTimeInterval(100_000_000)
        let day: TimeInterval = 24 * 60 * 60
        #expect(ClientCertificateSummary(subject: "a").expiry(now: now) == .valid)
        #expect(ClientCertificateSummary(subject: "a", expiresAt: now + 30 * day).expiry(now: now) == .valid)
        #expect(ClientCertificateSummary(subject: "a", expiresAt: now + 14 * day).expiry(now: now) == .expiringSoon)
        #expect(ClientCertificateSummary(subject: "a", expiresAt: now + 60).expiry(now: now) == .expiringSoon)
        #expect(ClientCertificateSummary(subject: "a", expiresAt: now).expiry(now: now) == .expired)
        #expect(ClientCertificateSummary(subject: "a", expiresAt: now - day).isExpired(now: now))
    }

    @Test("Origins use the scheme default port when the URL has none")
    func origins() {
        #expect(ClientCertificateOrigin(url: URL(string: "https://Example.com")!) == ClientCertificateOrigin(
            host: TestHost.example,
            port: 443
        ))
        #expect(ClientCertificateOrigin(url: URL(string: "http://\(TestHost.example)/api")!) == ClientCertificateOrigin(
            host: TestHost.example,
            port: 80
        ))
        #expect(ClientCertificateOrigin(url: URL(string: "https://192.168.1.10:3662")!)?.port == 3662)
        #expect(ClientCertificateOrigin(url: URL(string: "file:///tmp/x")!) == nil)
    }
}
