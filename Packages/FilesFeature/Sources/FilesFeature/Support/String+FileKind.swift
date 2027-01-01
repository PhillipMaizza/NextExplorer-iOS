import Foundation

extension String {
    var fileKind: String {
        (self as NSString).pathExtension.lowercased()
    }
}
