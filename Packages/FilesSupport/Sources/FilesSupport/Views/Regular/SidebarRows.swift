import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Constants {
    static let brandHeight: CGFloat = .size40
    #if os(macOS)
        static let logoSize: CGFloat = .size24
        static let brandLeading: CGFloat = .space12
    #else
        static let logoSize: CGFloat = .size32
        static let brandLeading: CGFloat = .space12 - (logoSize - SidebarRow<EmptyView>.Size.regular.iconSize) / 2
        static let brandTop: CGFloat = PaneBarMetrics.top + PaneBarMetrics.midline - brandHeight / 2
    #endif
    static let rowRadius: CGFloat = .radiusControl
    static let selectionShadowRadius: CGFloat = 1
    static let selectionShadowOffset: CGFloat = 1
    static let railRadius: CGFloat = .radiusMedium
    static let railDotInset: CGFloat = 9
}

public enum SidebarRail {
    public static let width: CGFloat = 84
    public static let item: CGFloat = .size48
}

public enum SidebarWidth {
    public static let min: CGFloat = 220
    public static let ideal: CGFloat = 280
    public static let max: CGFloat = 360
    public static let handle: CGFloat = .space8
    public static let collapseThreshold: CGFloat = (SidebarRail.width + min) / 2
    public static let panelAppearScale: CGFloat = 0.96
}

public extension EnvironmentValues {
    @Entry var isSidebarRail = false
    @Entry var sidebarToggle: SidebarToggle?
}

#if os(iOS)
    public enum PaneBarMetrics {
        public static let top: CGFloat = .space8
        public static let midline: CGFloat = .space32
    }

    public struct SidebarToggleButton: View {
        public init(toggle: SidebarToggle) {
            self.toggle = toggle
        }

        let toggle: SidebarToggle

        public var body: some View {
            Button { toggle() } label: {
                IconKit.sidebarToggle
                    .foregroundStyle(Color.regularChromeText)
                    .frame(width: Constants.brandHeight, height: Constants.brandHeight)
                    .contentShape(Circle())
            }
            .glassCircleButton()
            .accessibilityLabelWithTooltip(L10n.Menu.toggleSidebar)
        }
    }
#endif

@MainActor
public struct SidebarToggle {
    public init(toggle: @escaping () -> Void) {
        self.toggle = toggle
    }

    let toggle: () -> Void

    func callAsFunction() {
        toggle()
    }
}

public struct SidebarIdentity: View {
    #if os(macOS)
        let action: () -> Void

        public init(action: @escaping () -> Void) {
            self.action = action
        }
    #else
        public init() {}

        @Environment(\.sidebarToggle) private var sidebarToggle
    #endif
    @Environment(\.isSidebarRail) private var isRail
    @State private var isHovered = false

    public var body: some View {
        #if os(macOS)
            Button(action: action) { label }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
                .padding(.bottom, .space8)
                .onHover { isHovered = $0 }
                .help(L10n.Menu.about)
                .accessibilityLabel(L10n.Menu.about)
        #else
            label
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(AppIdentity.name)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity)
                .padding(.top, Constants.brandTop)
                .padding(.bottom, isRail ? .space16 : .space40)
                .overlay(alignment: .bottom) {
                    if let sidebarToggle, isRail {
                        SidebarToggleButton(toggle: sidebarToggle)
                            .offset(y: Constants.brandHeight)
                    }
                }
                .padding(.bottom, sidebarToggle != nil && isRail ? Constants.brandHeight + .space12 : .zero)
        #endif
    }

    private var label: some View {
        HStack(spacing: .space8) {
            IconKit.logo
                .resizable()
                .scaledToFit()
                .frame(width: Constants.logoSize, height: Constants.logoSize)
                .accessibilityHidden(true)
            if !isRail {
                #if os(macOS)
                    Text(AppIdentity.name)
                        .type(.headline4)
                        .foregroundStyle(Color.regularChromeText)
                        .lineLimit(1)
                #endif
                Spacer(minLength: .zero)
            }
        }
        .padding(.leading, isRail ? .zero : Constants.brandLeading)
        .padding(.trailing, isRail ? .zero : .space12)
        .sidebarItemFrame(isRail: isRail, height: Constants.brandHeight)
        .background(
            RoundedRectangle(
                cornerRadius: isRail ? Constants.railRadius : Constants.rowRadius,
                style: .continuous
            )
            .fill(isHovered ? Color.regularChromeHover : .clear)
        )
        .contentShape(Rectangle())
    }
}

public struct SidebarRow<Trailing: View>: View {
    public enum Size {
        case compact
        case regular

        var height: CGFloat {
            switch self {
            case .compact: 28
            #if os(macOS)
                case .regular: 36
            #else
                case .regular: .size44
            #endif
            }
        }

        public var iconSize: CGFloat {
            switch self {
            case .compact: 17
            case .regular: 18
            }
        }

        var iconSpacing: CGFloat {
            switch self {
            case .compact: .space12
            case .regular: .space8
            }
        }

        var rowGap: CGFloat {
            switch self {
            case .compact: .space2
            case .regular: .zero
            }
        }

        func textType(isSelected: Bool) -> Typography.TextType {
            switch self {
            case .compact: .body2(isSelected ? .semibold : .regular)
            case .regular: .body1(isSelected ? .semibold : .regular)
            }
        }
    }

    public let title: String
    public let icon: Image
    var isSelected = false
    public var size: Size = .compact
    var shortcut: String?
    var hasDot = false
    let action: () -> Void
    @ViewBuilder var trailing: () -> Trailing

    public init(
        title: String,
        icon: Image,
        isSelected: Bool = false,
        size: Size = .compact,
        shortcut: String? = nil,
        hasDot: Bool = false,
        action: @escaping () -> Void,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.title = title
        self.icon = icon
        self.isSelected = isSelected
        self.size = size
        self.shortcut = shortcut
        self.hasDot = hasDot
        self.action = action
        self.trailing = trailing
    }

    @Environment(\.isSidebarRail) private var isRail
    @State private var isHovered = false

    public var body: some View {
        Button(action: action) {
            HStack(spacing: size.iconSpacing) {
                icon
                    .resizable()
                    .scaledToFit()
                    .frame(width: size.iconSize, height: size.iconSize)
                    .foregroundStyle(isSelected ? Color.accent : Color.regularChromeSecondary)
                    .accessibilityHidden(true)
                if !isRail {
                    Text(title)
                        .type(size.textType(isSelected: isSelected))
                        .foregroundStyle(Color.regularChromeText)
                        .lineLimit(1)
                    Spacer(minLength: .zero)
                    if hasDot {
                        NewFilesDot()
                            .accessibilityHidden(true)
                    }
                    #if os(macOS)
                        if let shortcut {
                            RegularKeyHint(shortcut, isHighlighted: isSelected)
                        }
                    #endif
                    trailing()
                }
            }
            .padding(.horizontal, isRail ? .zero : .space12)
            .sidebarItemFrame(isRail: isRail, height: size.height)
            .overlay(alignment: .topTrailing) {
                if isRail, hasDot {
                    NewFilesDot()
                        .padding(Constants.railDotInset)
                        .accessibilityHidden(true)
                }
            }
            .sidebarSelection(isSelected: isSelected, isHovered: isHovered, isRail: isRail)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .padding(.vertical, size.rowGap)
        .onHover { isHovered = $0 }
        .help(isRail ? SidebarHelp.row(title: title, shortcut: shortcut) : "")
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

public extension SidebarRow where Trailing == EmptyView {
    init(
        title: String,
        icon: Image,
        isSelected: Bool = false,
        size: Size = .compact,
        shortcut: String? = nil,
        hasDot: Bool = false,
        action: @escaping () -> Void
    ) {
        self.init(
            title: title,
            icon: icon,
            isSelected: isSelected,
            size: size,
            shortcut: shortcut,
            hasDot: hasDot,
            action: action
        ) { EmptyView() }
    }
}

public extension View {
    func sidebarSelection(isSelected: Bool, isHovered: Bool, isRail: Bool = false) -> some View {
        let shape = RoundedRectangle(
            cornerRadius: isRail ? Constants.railRadius : Constants.rowRadius,
            style: .continuous
        )
        return background {
            if isSelected {
                shape
                    .fill(Color.regularSelection)
                    .shadow(
                        color: .regularCardShadow,
                        radius: Constants.selectionShadowRadius,
                        y: Constants.selectionShadowOffset
                    )
            } else if isHovered {
                shape.fill(Color.regularChromeHover)
            }
        }
        .contentShape(Rectangle())
    }

    func sidebarItemFrame(isRail: Bool, height: CGFloat) -> some View {
        frame(
            minWidth: isRail ? SidebarRail.item : nil,
            maxWidth: isRail ? SidebarRail.item : .infinity,
            minHeight: isRail ? SidebarRail.item : height,
            alignment: isRail ? .center : .leading
        )
    }
}

public enum MacShortcutHint {
    public static let settings = "\u{2318},"
    public static let search = "\u{2318}K"
    static let find = "\u{2318}F"
    public static let escape = "esc"
    public static let arrows = "\u{2191}\u{2193}"
    public static let sideArrows = "\u{2190}\u{2192}"
    public static let back = "\u{2318}["
    public static let enter = "\u{21B5}"
    public static let space = "space"

    public static func tab(_ number: Int) -> String {
        "\u{2318}\(number)"
    }
}

#Preview("Identity") {
    Group {
        #if os(macOS)
            SidebarIdentity {}
        #else
            SidebarIdentity()
        #endif
    }
    .padding()
    .frame(width: SidebarWidth.ideal)
}

#Preview("Rows") {
    VStack(spacing: 0) {
        SidebarRow(
            title: L10n.Tab.browse,
            icon: IconKit.regularSidebarBrowse,
            isSelected: true,
            size: .regular,
            shortcut: MacShortcutHint.tab(1),
            action: {}
        )
        SidebarRow(
            title: L10n.Tab.offline,
            icon: IconKit.regularSidebarOffline,
            size: .regular,
            shortcut: MacShortcutHint.tab(4),
            hasDot: true,
            action: {}
        )
        SidebarRow(title: L10n.Tab.settings, icon: IconKit.regularSidebarSettings, size: .regular, action: {})
    }
    .padding()
    .frame(width: SidebarWidth.ideal)
}

#if os(iOS)
    extension View {
        @ViewBuilder
        func glassCircleButton() -> some View {
            if #available(iOS 26.0, *) {
                buttonStyle(.glass)
                    .buttonBorderShape(.circle)
            } else {
                buttonStyle(.toolbarCircle)
            }
        }
    }
#endif
