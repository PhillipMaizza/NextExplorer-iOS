import Foundation

public extension String {
    var fileKind: String {
        (self as NSString).pathExtension.lowercased()
    }
}
