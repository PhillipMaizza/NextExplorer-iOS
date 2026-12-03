import Foundation

public struct AccountServer: Equatable, Identifiable, Sendable {
    public let serverURL: URL
    public var accountNames: [String]

    public init(serverURL: URL, accountNames: [String]) {
        self.serverURL = serverURL
        self.accountNames = accountNames
    }

    public var id: URL {
        serverURL
    }

    public var host: String {
        serverURL.serverHost
    }
}

public extension [AccountSummary] {
    var servers: [AccountServer] {
        var servers: [AccountServer] = []
        for account in filter(\.isActive) + filter({ !$0.isActive }) {
            if let index = servers.firstIndex(where: { $0.serverURL == account.serverURL }) {
                servers[index].accountNames.append(account.displayName)
            } else {
                servers.append(AccountServer(serverURL: account.serverURL, accountNames: [account.displayName]))
            }
        }
        return servers
    }
}
