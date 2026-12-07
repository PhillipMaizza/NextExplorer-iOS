import Foundation

public enum SampleServer {
    public static let host = "nextexplorer.example.com"
    public static let filesHost = "files.example.com"
    public static let otherHost = "other.example.com"
    public static let url = URL(string: "https://\(host)") ?? URL(fileURLWithPath: "/")
    public static let filesURL = URL(string: "https://\(filesHost)") ?? URL(fileURLWithPath: "/")
    public static let cloudURL = URL(string: "https://cloud.example.com") ?? URL(fileURLWithPath: "/")
    public static let exampleURL = URL(string: "https://example.com") ?? URL(fileURLWithPath: "/")
}
