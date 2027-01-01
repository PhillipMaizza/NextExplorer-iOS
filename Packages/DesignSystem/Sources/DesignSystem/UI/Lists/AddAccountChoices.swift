import CoreModels
import Localization
import SampleData
import SwiftUI

struct AddAccountChoiceLabel: View {
    private static let titleMinimumScale: CGFloat = 0.75
    let choice: AddAccountChoice
    let tileSize: CGFloat

    var body: some View {
        HStack(spacing: .space12) {
            switch choice {
            case let .server(server):
                ServerInitialTile(initial: server.initial, tintKey: server.host, size: tileSize)
            case .anotherServer:
                EmptyGuideTile(icon: IconKit.web, size: tileSize, tone: .neutral)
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

enum AddAccountChoice: Identifiable, Equatable {
    case server(AccountServer)
    case anotherServer

    static func all(_ servers: [AccountServer]) -> [AddAccountChoice] {
        servers.map(AddAccountChoice.server) + [.anotherServer]
    }

    var id: String {
        switch self {
        case let .server(server): server.serverURL.absoluteString
        case .anotherServer: ""
        }
    }

    var serverURL: URL? {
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
    let tintKey: String
    let size: CGFloat

    var body: some View {
        if let initial {
            Text(String(initial))
                .type(.body2(.bold))
                .foregroundStyle(Color.categoricalText(for: tintKey))
                .frame(width: size, height: size)
                .background(
                    Color.categoricalFill(for: tintKey),
                    in: RoundedRectangle(cornerRadius: size * .tileCornerRatio, style: .continuous)
                )
                .accessibilityHidden(true)
        } else {
            EmptyGuideTile(icon: IconKit.serverRack, size: size, tone: .neutral)
        }
    }
}

extension AccountServer {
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
            serverURL: SampleServer.url,
            accountNames: [SampleName.janeDoe]
        ),
    ]
    VStack(alignment: .leading, spacing: .space12) {
        ForEach(AddAccountChoice.all(servers)) { AddAccountChoiceLabel(choice: $0, tileSize: .size36) }
    }
    .padding(.space24)
}
