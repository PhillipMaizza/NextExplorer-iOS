import Foundation

public enum SampleServer {
    public static let url = URL(string: "https://nextexplorer.example.com") ?? URL(fileURLWithPath: "/")
    public static let cloudURL = URL(string: "https://cloud.example.com") ?? URL(fileURLWithPath: "/")
    public static let exampleURL = URL(string: "https://example.com") ?? URL(fileURLWithPath: "/")
}
