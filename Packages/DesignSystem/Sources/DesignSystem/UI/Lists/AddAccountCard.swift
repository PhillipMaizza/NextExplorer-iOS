import CoreModels
import Localization
import SwiftUI

private enum Metrics {
    static let tileSize: CGFloat = .size36
    static let rowHeight: CGFloat = 60
}

public enum AddAccountCardPhase: Equatable {
    case hidden
    case shown
    case picked(URL?)
}

public extension View {
    func addAccountCard(
        _ phase: Binding<AddAccountCardPhase>,
        servers: [AccountServer],
        add: @escaping (URL?) -> Void
    ) -> some View {
        dsSheet(
            isPresented: Binding(
                get: { phase.wrappedValue == .shown },
                set: { isShown in
                    if !isShown, phase.wrappedValue == .shown {
                        phase.wrappedValue = .hidden
                    }
                }
            ),
            onDismiss: {
                if case let .picked(serverURL) = phase.wrappedValue {
                    add(serverURL)
                }
                phase.wrappedValue = .hidden
            }
        ) {
            AddAccountCard(servers: servers) {
                phase.wrappedValue = .hidden
            } add: { serverURL in
                phase.wrappedValue = .picked(serverURL)
            }
        }
    }
}

struct AddAccountCard: View {
    let servers: [AccountServer]
    let onClose: () -> Void
    let add: (URL?) -> Void

    var body: some View {
        DSDynamicHeightSheet {
            VStack(spacing: .space16) {
                DSSheetHeader(
                    icon: IconKit.plus,
                    title: L10n.Settings.addAccount,
                    tint: .primaryDS,
                    closeAccessibilityLabel: L10n.Common.close,
                    onClose: onClose
                )
                AddAccountChoiceCard(servers: servers, add: add)
            }
            .padding(.space24)
        }
    }
}

public struct AddAccountChoiceCard: View {
    let servers: [AccountServer]
    let add: (URL?) -> Void

    public init(servers: [AccountServer], add: @escaping (URL?) -> Void) {
        self.servers = servers
        self.add = add
    }

    public var body: some View {
        let choices = AddAccountChoice.all(servers)
        VStack(spacing: .zero) {
            ForEach(choices) { choice in
                if choice != choices.first {
                    Divider()
                }
                row(choice)
            }
        }
        .dsCard(padding: .zero)
    }

    private func row(_ choice: AddAccountChoice) -> some View {
        Button { add(choice.serverURL) } label: {
            HStack(spacing: .space12) {
                AddAccountChoiceLabel(choice: choice, tileSize: Metrics.tileSize)
                Spacer(minLength: .zero)
                IconKit.chevronRight
                    .iconFrame(.iconXSmall)
                    .foregroundStyle(Color.secondaryDS)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, .space16)
            .frame(minHeight: Metrics.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#Preview("Add account card") {
    AddAccountCard(
        servers: [
            AccountServer(
                serverURL: URL(string: "https://\(UITestFixture.Host.primary.rawValue)") ?? URL(fileURLWithPath: "/"),
                accountNames: [UITestFixture.SignedInAccount.username.rawValue]
            ),
        ],
        onClose: {},
        add: { _ in }
    )
}
