import Foundation

public enum ByteSize {
    public static let kibibyte = 1024
    public static let mebibyte = 1024 * kibibyte
    public static let gibibyte = 1024 * mebibyte
}

public extension TimeInterval {
    static let hour: TimeInterval = 60 * 60
    static let day: TimeInterval = 24 * hour
}
