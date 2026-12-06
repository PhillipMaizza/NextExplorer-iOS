import Foundation

public enum AppIdentity {
    public static let bundleIdentifier = "com.phillipmaizza.nextexplorer"

    public static var name: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String
            ?? ""
    }
}
