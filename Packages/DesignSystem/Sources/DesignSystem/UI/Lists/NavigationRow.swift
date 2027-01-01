import SwiftUI

private enum Constants {
    /// A trailing detail (e.g. a server host:port) stays on one line and shrinks to fit the
    /// space the title leaves before it would truncate.
    static let detailMinScale: CGFloat = 0.6
}

/// A tappable settings style row: a leading icon, a title, and a trailing accessory
/// (disclosure chevron, a trailing detail string, or nothing). The whole row width is the
/// hit target: the shape every `Button` driven Settings row shares, so taps land the same
/// way on every one of them.
///
/// For a switch use `DSToggleRow`; for a plain push segue a `NavigationLink` in a `List` is
/// already full width and needs nothing from here.
public struct DSNavigationRow: View {
    public enum Accessory: Equatable {
        /// Disclosure chevron: the row pushes a screen.
        case chevron
        /// A trailing secondary string (a size, a current value) and no chevron.
        case detail(String)
        case linkDetail(String)
        case navigation(value: String)
        case none
    }

    public enum Role {
        case standard
        /// Accent tinted title and icon: a soft destructive action (clear cache, ...).
        case accent
        case accentIcon
        case destructive
        case unavailable
    }

    private let title: String
    private let subtitle: String?
    private let icon: Image
    private let accessory: Accessory
    private let role: Role
    private let isLoading: Bool
    /// `nil` renders a static, non interactive row (a read only info line in the same shape).
    private let action: (() -> Void)?

    public init(
        title: String,
        subtitle: String? = nil,
        icon: Image,
        accessory: Accessory = .chevron,
        role: Role = .standard,
        isLoading: Bool = false,
        action: (() -> Void)? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.accessory = accessory
        self.role = role
        self.isLoading = isLoading
        self.action = action
    }

    public var body: some View {
        if let action {
            Button(role: role.buttonRole, action: action) {
                rowLabel
            }
            .buttonStyle(DSPressableButtonStyle())
            .disabled(isLoading)
        } else {
            rowLabel
        }
    }

    private var titleText: some View {
        VStack(alignment: .leading, spacing: .space2) {
            Text(title).type(.body2(role.titleTrait), style: role.titleStyle)
            if let subtitle {
                Text(subtitle).type(.body3(.regular), style: .secondary)
            }
        }
    }

    private var rowLabel: some View {
        Label {
            if accessory == .chevron {
                HStack(spacing: .space8) {
                    titleText
                    Spacer(minLength: .space8)
                    accessoryView
                }
            } else {
                DSTitleValueStack { titleText } value: { accessoryView }
            }
        } icon: {
            icon
                .resizable()
                .scaledToFit()
                .foregroundStyle(role.iconColor)
                .regularSquare(.size20)
        }
        .rowLabels()
        .fullRowHitArea()
        .contentShape(Rectangle())
    }

    /// A numeric text transition so a changing value (a cache/offline size after a clear)
    /// rolls over instead of snapping.
    private func detailText(_ text: String, trait: Typography.Trait, style: Typography.TextStyle) -> some View {
        Text(text)
            .type(.body2(trait), style: style)
            .lineLimit(1)
            .minimumScaleFactor(Constants.detailMinScale)
            .truncationMode(.tail)
            .contentTransition(.numericText())
            .animation(DSMotion.quickFade, value: text)
    }

    @ViewBuilder
    private var accessoryView: some View {
        if isLoading {
            DSSpinner(size: .small)
        } else {
            accessoryContent
        }
    }

    @ViewBuilder
    private var accessoryContent: some View {
        switch accessory {
        case .chevron:
            DSChevron()
        case let .detail(text):
            detailText(text, trait: .regular, style: .secondary)
        case let .linkDetail(text):
            detailText(text, trait: .semibold, style: .link)
        case let .navigation(value):
            HStack(spacing: .space8) {
                detailText(value, trait: .regular, style: .secondary)
                DSChevron()
            }
        case .none:
            EmptyView()
        }
    }
}

extension DSNavigationRow.Role {
    var titleStyle: Typography.TextStyle {
        switch self {
        case .standard: .primaryOnSurface
        case .accent: .link
        case .accentIcon: .primaryOnSurface
        case .destructive: .error
        case .unavailable: .tertiary
        }
    }

    var titleTrait: Typography.Trait {
        switch self {
        case .standard, .accentIcon, .unavailable: .regular
        case .accent, .destructive: .semibold
        }
    }

    var iconColor: Color {
        switch self {
        case .standard: .secondaryDS
        case .accent, .accentIcon: .accentText
        case .destructive: .negativeText
        case .unavailable: .tertiaryText
        }
    }

    var buttonRole: ButtonRole? {
        switch self {
        case .destructive: .destructive
        case .standard, .accent, .accentIcon, .unavailable: nil
        }
    }
}

#Preview {
    VStack(spacing: 0) {
        DSNavigationRow(title: "User Management", icon: IconKit.people) {}
        DSNavigationRow(title: "Change Password", icon: IconKit.key) {}
        DSNavigationRow(title: "Clear Cache", icon: IconKit.delete, accessory: .detail("128 MB"), role: .accent) {}
        DSNavigationRow(
            title: "Server",
            icon: IconKit.serverRack,
            accessory: .detail("files.a-very-long-subdomain.example.com:8443")
        ) {}
        DSNavigationRow(title: "Sign Out", icon: IconKit.signOut, accessory: .none, role: .destructive) {}
    }
    .padding(.space16)
    .background(Color.backgroundSecondary, in: RoundedRectangle(cornerRadius: .radiusCard))
    .padding(.space16)
    .background(Color.backgroundPrimary)
}
