import CoreModels
import Localization
import SwiftUI

public struct AddAccountChoiceLabel: View {
    private static let titleMinimumScale: CGFloat = 0.75
    let choice: AddAccountChoice
    let tileSize: CGFloat

    public init(choice: AddAccountChoice, tileSize: CGFloat) {
        self.choice = choice
        self.tileSize = tileSize
    }

    public var body: some View {
        HStack(spacing: .space12) {
            switch choice {
            case let .server(server):
                ServerInitialTile(initial: server.initial, tint: Color.categorical(for: server.host), size: tileSize)
            case .anotherServer:
                EmptyGuideTile(icon: IconKit.globe, size: tileSize, tone: .neutral)
            }
            VStack(alignment: .leading, spacing: .zero) {
                Text(choice.title)
                    .type(.body2(.semibold))
                    .foregroundStyle(Color.primaryDS)
                    .lineLimit(1)
                    .minimumScaleFactor(Self.titleMinimumScale)
                    .truncationMode(.middle)
                Text(choice.detail)
                    .type(.body3(.regular))
                    .foregroundStyle(Color.secondaryDS)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

public enum AddAccountChoice: Identifiable, Equatable {
    case server(AccountServer)
    case anotherServer

    public static func all(_ servers: [AccountServer]) -> [AddAccountChoice] {
        servers.map(AddAccountChoice.server) + [.anotherServer]
    }

    public var id: String {
        switch self {
        case let .server(server): server.serverURL.absoluteString
        case .anotherServer: ""
        }
    }

    public var serverURL: URL? {
        switch self {
        case let .server(server): server.serverURL
        case .anotherServer: nil
        }
    }

    var title: String {
        switch self {
        case let .server(server): server.host
        case .anotherServer: L10n.MacSettings.anotherServer
        }
    }

    var detail: String {
        switch self {
        case let .server(server): server.accountNamesText
        case .anotherServer: L10n.MacSettings.anotherServerDetail
        }
    }
}

private struct ServerInitialTile: View {
    let initial: Character?
    let tint: Color
    let size: CGFloat

    var body: some View {
        if let initial {
            Text(String(initial))
                .type(.body2(.bold))
                .foregroundStyle(Color.white)
                .frame(width: size, height: size)
                .background(
                    tint,
                    in: RoundedRectangle(cornerRadius: size * .tileCornerRatio, style: .continuous)
                )
                .accessibilityHidden(true)
        } else {
            EmptyGuideTile(icon: IconKit.serverRack, size: size, tone: .neutral)
        }
    }
}

public extension AccountServer {
    var initial: Character? {
        host.first { $0.isASCII && ($0.isLetter || $0.isNumber) }?.uppercased().first
    }

    var accountNamesText: String {
        accountNames.formatted(.list(type: .and, width: .narrow))
    }
}

#Preview("Add account choices") {
    let servers = [
        AccountServer(
            serverURL: URL(string: "https://\(UITestFixture.Host.primary.rawValue)") ?? URL(fileURLWithPath: "/"),
            accountNames: [UITestFixture.SignedInAccount.username.rawValue]
        ),
    ]
    VStack(alignment: .leading, spacing: .space12) {
        ForEach(AddAccountChoice.all(servers)) { AddAccountChoiceLabel(choice: $0, tileSize: .size36) }
    }
    .padding(.space24)
}
