import Foundation
import Network

public enum LocalNetworkHost {
    private static let suffixes = [".local", ".lan", ".home", ".internal", ".home.arpa"]

    public static func contains(_ host: String?) -> Bool {
        guard let host = host?.lowercased(), !host.isEmpty, host != "localhost" else { return false }
        if let address = IPv4Address(host) {
            return isPrivate(Array(address.rawValue))
        }
        if let address = IPv6Address(host.trimmingCharacters(in: ["[", "]"])) {
            return address.isLinkLocal || address.isUniqueLocal
        }
        return !host.contains(".") || suffixes.contains(where: host.hasSuffix)
    }

    private static func isPrivate(_ bytes: [UInt8]) -> Bool {
        switch (bytes[0], bytes[1]) {
        case (10, _), (192, 168), (169, 254), (172, 16 ... 31): true
        default: false
        }
    }
}
