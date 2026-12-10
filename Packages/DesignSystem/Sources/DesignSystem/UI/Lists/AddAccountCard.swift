import CoreModels
import Localization
import SwiftUI

private enum Metrics {
    static let maxHeightFraction: CGFloat = 0.9
    static let rowHeight: CGFloat = 60
}

public enum AddAccountCardPhase: Equatable {
    case hidden
    case shown
    case picked(URL?)
    case wentBack
}

public extension View {
    func addAccountCard(
        _ phase: Binding<AddAccountCardPhase>,
        servers: [AccountServer],
        back: (() -> Void)? = nil,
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
                } else if phase.wrappedValue == .wentBack {
                    back?()
                }
                phase.wrappedValue = .hidden
            }
        ) {
            DSDynamicHeightSheet(maxHeightFraction: Metrics.maxHeightFraction, dragIndicator: .hidden) {
                VStack(spacing: .space16) {
                    DSSheetHeader(
                        icon: IconKit.plus,
                        title: L10n.Settings.addAccount,
                        tint: .primaryDS,
                        closeAccessibilityLabel: L10n.Common.close,
                        closeStyle: .glass,
                        back: back.map { _ in
                            .init(accessibilityLabel: L10n.Common.back) { phase.wrappedValue = .wentBack }
                        }
                    ) {
                        phase.wrappedValue = .hidden
                    }
                    AddAccountChoiceCard(servers: servers) { serverURL in
                        phase.wrappedValue = .picked(serverURL)
                    }
                }
                .padding(.space24)
            }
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
                AddAccountChoiceLabel(choice: choice, tileSize: .size36)
                Spacer(minLength: .zero)
                DSChevron()
            }
            .padding(.horizontal, .space16)
            .frame(minHeight: Metrics.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#Preview("Add account card") {
    AddAccountChoiceCard(
        servers: [
            AccountServer(
                serverURL: SampleServer.url,
                accountNames: [SampleName.janeDoe]
            ),
        ],
        add: { _ in }
    )
}
