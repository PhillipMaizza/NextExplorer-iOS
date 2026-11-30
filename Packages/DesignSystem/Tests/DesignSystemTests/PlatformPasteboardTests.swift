@testable import DesignSystem
import Testing
import TestUtils
#if os(iOS)
    import UIKit
#elseif os(macOS)
    import AppKit
#endif

@MainActor
@Suite("PlatformPasteboard")
struct PlatformPasteboardTests {
    private enum Constants {
        static let secret = "nxt_3f9a0c1e7b2d4a8f"
    }

    #if os(iOS)
        @Test("a copied secret can be pasted on this device")
        func secretIsReadable() throws {
            let pasteboard = try #require(UIPasteboard(name: UIPasteboard.Name(TestID.name()), create: true))
            defer { UIPasteboard.remove(withName: pasteboard.name) }

            PlatformPasteboard.copySecret(Constants.secret, to: pasteboard)

            #expect(pasteboard.string == Constants.secret)
        }
    #elseif os(macOS)
        @Test("a copied secret is marked concealed so clipboard history skips it")
        func secretIsConcealed() {
            let pasteboard = NSPasteboard(name: NSPasteboard.Name(TestID.name()))
            defer { pasteboard.releaseGlobally() }

            PlatformPasteboard.copySecret(Constants.secret, to: pasteboard)

            #expect(pasteboard.string(forType: .string) == Constants.secret)
            #expect(pasteboard.types?.contains(NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")) == true)
        }
    #endif
}
