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

enum SidebarRail {
    static let width: CGFloat = 84
    static let item: CGFloat = .size48
}

enum SidebarWidth {
    static let min: CGFloat = 220
    static let ideal: CGFloat = 280
    static let max: CGFloat = 360
    static let handle: CGFloat = .space8
    static let collapseThreshold: CGFloat = (SidebarRail.width + min) / 2
    static let panelAppearScale: CGFloat = 0.96
}

extension EnvironmentValues {
    @Entry var isSidebarRail = false
    @Entry var macAccountPanel: Binding<DisclosureState> = .constant(.collapsed)
    @Entry var sidebarToggle: SidebarToggle?
}

#if os(iOS)
    enum PaneBarMetrics {
        static let top: CGFloat = .space8
        static let midline: CGFloat = .space32
    }

    struct SidebarToggleButton: View {
        let toggle: SidebarToggle

        var body: some View {
            Button { toggle() } label: {
                IconKit.sidebarToggle
                    .foregroundStyle(Color.macChromeText)
                    .frame(width: Constants.brandHeight, height: Constants.brandHeight)
                    .contentShape(Circle())
            }
            .glassCircleButton()
            .accessibilityLabelWithTooltip(L10n.Menu.toggleSidebar)
        }
    }
#endif

@MainActor
struct SidebarToggle {
    let toggle: () -> Void

    func callAsFunction() {
        toggle()
    }
}

struct SidebarIdentity: View {
    #if os(macOS)
        let action: () -> Void
    #else
        @Environment(\.sidebarToggle) private var sidebarToggle
    #endif
    @Environment(\.isSidebarRail) private var isRail
    @State private var isHovered = false

    var body: some View {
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
                        .foregroundStyle(Color.macChromeText)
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
            .fill(isHovered ? Color.macChromeHover : .clear)
        )
        .contentShape(Rectangle())
    }
}

struct SidebarRow<Trailing: View>: View {
    enum Size {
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

        var iconSize: CGFloat {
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

    let title: String
    let icon: Image
    var isSelected = false
    var size: Size = .compact
    var shortcut: String?
    var hasDot = false
    let action: () -> Void
    @ViewBuilder var trailing: () -> Trailing
    @Environment(\.isSidebarRail) private var isRail
    @State private var isHovered = false

    private var tooltip: String {
        [title, shortcut].compactMap(\.self).joined(separator: "  ")
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: size.iconSpacing) {
                icon
                    .resizable()
                    .scaledToFit()
                    .frame(width: size.iconSize, height: size.iconSize)
                    .foregroundStyle(isSelected ? Color.accentText : Color.macChromeSecondary)
                    .accessibilityHidden(true)
                if !isRail {
                    Text(title)
                        .type(size.textType(isSelected: isSelected))
                        .foregroundStyle(Color.macChromeText)
                        .lineLimit(1)
                    Spacer(minLength: .zero)
                    if hasDot {
                        NewFilesDot()
                            .accessibilityHidden(true)
                    }
                    #if os(macOS)
                        if let shortcut {
                            MacKeyHint(shortcut, isHighlighted: isSelected)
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
        .help(isRail ? tooltip : "")
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

extension SidebarRow where Trailing == EmptyView {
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

extension View {
    func sidebarSelection(isSelected: Bool, isHovered: Bool, isRail: Bool = false) -> some View {
        let shape = RoundedRectangle(
            cornerRadius: isRail ? Constants.railRadius : Constants.rowRadius,
            style: .continuous
        )
        return background {
            if isSelected {
                shape
                    .fill(Color.macSelection)
                    .shadow(
                        color: .macCardShadow,
                        radius: Constants.selectionShadowRadius,
                        y: Constants.selectionShadowOffset
                    )
            } else if isHovered {
                shape.fill(Color.macChromeHover)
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

enum MacShortcutHint {
    static let settings = "\u{2318},"
    static let search = "\u{2318}K"
    static let find = "\u{2318}F"
    static let escape = "esc"
    static let arrows = "\u{2191}\u{2193}"
    static let sideArrows = "\u{2190}\u{2192}"
    static let back = "\u{2318}["
    static let enter = "\u{21B5}"
    static let space = "space"

    static func tab(_ number: Int) -> String {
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
            icon: IconKit.macSidebarBrowse,
            isSelected: true,
            size: .regular,
            shortcut: MacShortcutHint.tab(1),
            action: {}
        )
        SidebarRow(
            title: L10n.Tab.offline,
            icon: IconKit.macSidebarOffline,
            size: .regular,
            shortcut: MacShortcutHint.tab(4),
            hasDot: true,
            action: {}
        )
        SidebarRow(title: L10n.Tab.settings, icon: IconKit.macSidebarSettings, size: .regular, action: {})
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
