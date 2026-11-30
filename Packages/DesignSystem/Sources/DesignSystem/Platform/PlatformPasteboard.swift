#if os(iOS)
    import UIKit
    import UniformTypeIdentifiers
#elseif os(macOS)
    import AppKit
#endif

@MainActor
public enum PlatformPasteboard {
    public static func copy(_ string: String) {
        #if os(iOS)
            UIPasteboard.general.string = string
        #elseif os(macOS)
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(string, forType: .string)
        #endif
    }

    #if os(iOS)
        public static func copySecret(_ string: String, to pasteboard: UIPasteboard = .general) {
            pasteboard.setItems(
                [[UTType.plainText.identifier: string]],
                options: [
                    .localOnly: true,
                    .expirationDate: Date().addingTimeInterval(Constants.secretLifetime),
                ]
            )
        }
    #elseif os(macOS)
        public static func copySecret(_ string: String, to pasteboard: NSPasteboard = .general) {
            pasteboard.clearContents()
            pasteboard.declareTypes([.string, concealedType], owner: nil)
            pasteboard.setString(string, forType: .string)
            pasteboard.setString("", forType: concealedType)
        }

        static let concealedType = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
    #endif

    private enum Constants {
        static let secretLifetime: TimeInterval = 120
    }
}
