import Foundation

public enum AppIdentity {
    public static let bundleIdentifier = "com.phillipmaizza.nextexplorer"
    #if os(macOS)
        private static let storeScheme = "macappstore"
    #else
        private static let storeScheme = "https"
    #endif
    public static let reviewPage = URL(string: "\(storeScheme)://apps.apple.com/app/id6811976306?action=write-review")!

    public static var appIdentifierPrefix: String? {
        guard
            let prefix = Bundle.main.object(forInfoDictionaryKey: "AppIdentifierPrefix") as? String,
            !prefix.isEmpty, !prefix.hasPrefix("$(")
        else { return nil }
        return prefix
    }

    public static var name: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String
            ?? ""
    }
}
