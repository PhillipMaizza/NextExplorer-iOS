import CoreModels
import Localization
import SwiftUI

private enum Metrics {
    static let ringDash: CGFloat = 3
    static let tileSize: CGFloat = .size32
    static let rowHeight: CGFloat = .size48
    static let hoverOpacity: Double = 0.08
}

public enum AddAccountMenuPhase: Equatable {
    case closed
    case open

    public var toggled: Self {
        self == .open ? .closed : .open
    }

    public var disclosureChevron: Image {
        self == .open ? IconKit.chevronDown : IconKit.chevronRight
    }

    public var accessibilityTraits: AccessibilityTraits {
        self == .open ? .isSelected : []
    }
}

public extension StrokeStyle {
    static let addAccountRing = StrokeStyle(lineWidth: .borderWidthFocused, dash: [Metrics.ringDash, Metrics.ringDash])
}

public extension View {
    func onHoverEnter(_ action: @escaping () -> Void) -> some View {
        onHover { isInside in
            if isInside {
                action()
            }
        }
    }
}

public struct AddAccountChoiceList: View {
    public static let panelWidth: CGFloat = 340

    let servers: [AccountServer]
    let showsHeader: Bool
    let add: (URL?) -> Void

    public init(servers: [AccountServer], showsHeader: Bool = true, add: @escaping (URL?) -> Void) {
        self.servers = servers
        self.showsHeader = showsHeader
        self.add = add
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: .zero) {
            if showsHeader {
                Text(L10n.MacSettings.addAccountOnHeader)
                    .type(.caption(.semibold))
                    .foregroundStyle(Color.secondaryDS)
                    .padding(.horizontal, .space12)
                    .padding(.vertical, .space4)
                    .accessibilityAddTraits(.isHeader)
            }
            ForEach(AddAccountChoice.all(servers)) { choice in
                if choice == .anotherServer {
                    Divider()
                        .padding(.vertical, .space4)
                }
                AddAccountChoiceRow(choice: choice) { add(choice.serverURL) }
            }
        }
    }
}

public struct AddAccountChooser<Label: View>: View {
    let servers: [AccountServer]
    let arrowEdge: Edge
    let add: (URL?) -> Void
    @ViewBuilder let label: () -> Label

    @State private var isPresented = false

    public init(
        servers: [AccountServer],
        arrowEdge: Edge = .top,
        add: @escaping (URL?) -> Void,
        @ViewBuilder label: @escaping () -> Label
    ) {
        self.servers = servers
        self.arrowEdge = arrowEdge
        self.add = add
        self.label = label
    }

    public var body: some View {
        Button { isPresented = true } label: {
            label()
        }
        .dsPopover(isPresented: $isPresented, arrowEdge: arrowEdge) {
            AddAccountPopoverContent(servers: servers, dismiss: { isPresented = false }, add: add)
        }
    }
}

private struct AddAccountPopoverContent: View {
    let servers: [AccountServer]
    let dismiss: () -> Void
    let add: (URL?) -> Void

    #if os(iOS)
        @Environment(\.closeDSPopover) private var closePopover
    #endif

    var body: some View {
        AddAccountChoiceList(servers: servers) { serverURL in
            #if os(iOS)
                if let closePopover {
                    closePopover { add(serverURL) }
                    return
                }
            #endif
            dismiss()
            add(serverURL)
        }
        .padding(.space8)
        .frame(width: AddAccountChoiceList.panelWidth)
    }
}

private struct AddAccountChoiceRow: View {
    let choice: AddAccountChoice
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            AddAccountChoiceLabel(choice: choice, tileSize: Metrics.tileSize)
                .padding(.horizontal, .space12)
                .frame(maxWidth: .infinity, minHeight: Metrics.rowHeight, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: .radiusSmall, style: .continuous)
                        .fill(isHovered ? Color.primaryDS.opacity(Metrics.hoverOpacity) : .clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

#Preview("Add account choice list") {
    AddAccountChoiceList(
        servers: [
            AccountServer(
                serverURL: URL(string: "https://\(UITestFixture.Host.primary.rawValue)") ?? URL(fileURLWithPath: "/"),
                accountNames: [UITestFixture.SignedInAccount.username.rawValue]
            ),
        ]
    ) { _ in }
        .padding(.space8)
        .frame(width: AddAccountChoiceList.panelWidth)
}
