import SwiftUI

public enum ActionMenuMetrics {
    public static let iconSize: CGFloat = 13
    static let rowRadius: CGFloat = .radiusSmall
    static let chevronSize: CGFloat = 10
    static let dividerInset: CGFloat = .space8
    #if os(iOS)
        static let width: CGFloat = 280
        static let padding: CGFloat = .space8
        static let rowSpacing: CGFloat = .space12
        static let rowIconSize: CGFloat = .iconSmall
        static let rowHeight: CGFloat = .size44
        static let dividerSpacing: CGFloat = .space4
    #else
        static let width: CGFloat = 250
        static let padding: CGFloat = 5
        static let rowSpacing: CGFloat = .space8
        static let rowIconSize: CGFloat = 15
        static let dividerSpacing: CGFloat = 5
    #endif
}

private typealias Metrics = ActionMenuMetrics

public enum ActionMenuAccessory: Equatable {
    case none
    case shortcut(String)
    case submenu
}

public struct ActionMenuPanel<Content: View>: View {
    @ViewBuilder let content: () -> Content

    public init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: .zero) {
            Group(subviews: content()) { subviews in
                ForEach(Array(subviews).separated { $0.containerValues.isMacActionMenuDivider }) { $0 }
            }
        }
        .padding(Metrics.padding)
        .frame(width: Metrics.width)
        .buttonStyle(.plain)
        .presentationBackground(Color.regularCard)
    }
}

extension Array {
    func separated(isDivider: (Element) -> Bool) -> [Element] {
        var kept: [Element] = []
        for row in self where !isDivider(row) || kept.last.map(isDivider) == false {
            kept.append(row)
        }
        while let last = kept.last, isDivider(last) {
            kept.removeLast()
        }
        return kept
    }
}

extension ContainerValues {
    @Entry var isMacActionMenuDivider = false
    @Entry var regularActionMenuItem: ActionMenuItem?
}

public struct ActionMenuRow: View {
    let title: String
    var subtitle: String?
    let icon: Image
    var accessory = ActionMenuAccessory.none
    var isDestructive = false
    @State private var isHovered = false
    public init(
        _ title: String,
        subtitle: String? = nil,
        icon: Image,
        accessory: ActionMenuAccessory = .none,
        isDestructive: Bool = false
    ) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.accessory = accessory
        self.isDestructive = isDestructive
    }

    public var body: some View {
        HStack(spacing: Metrics.rowSpacing) {
            icon
                .resizable()
                .scaledToFit()
                .regularSquare(Metrics.rowIconSize)
                .foregroundStyle(labelColor)
            VStack(alignment: .leading, spacing: .space2) {
                Text(title)
                    .type(Self.titleType)
                    .foregroundStyle(labelColor)
                    .lineLimit(1)
                if let subtitle {
                    Text(subtitle)
                        .type(.caption(.regular), style: .secondary)
                        .lineLimit(1)
                }
            }
            .padding(.vertical, subtitle == nil ? .zero : .space4)
            Spacer(minLength: .space12)
            switch accessory {
            case .none:
                EmptyView()
            case let .shortcut(keys):
                Text(keys)
                    .type(.body3(.regular), style: .secondary)
            case .submenu:
                IconKit.chevronRight
                    .resizable()
                    .scaledToFit()
                    .regularSquare(Metrics.chevronSize)
                    .foregroundStyle(Color.regularChromeSecondary)
            }
        }
        .regularContextMenuRow(isHighlighted: isHovered)
        .onHover { isHovered = $0 }
    }

    private var labelColor: Color {
        isDestructive ? Color.negativeText : .primaryDS
    }

    #if os(iOS)
        private static let titleType = Typography.TextType.body1(.regular)
    #else
        private static let titleType = Typography.TextType.body2(.regular)
    #endif
}

public struct ActionMenuButton: View {
    let title: String
    var subtitle: String?
    let icon: Image
    var accessory = ActionMenuAccessory.none
    var isDestructive = false
    let action: () -> Void
    @Environment(\.dismiss) private var dismiss
    #if os(iOS)
        @Environment(\.closeDSPopover) private var closePopover
    #endif

    public init(
        _ title: String,
        subtitle: String? = nil,
        icon: Image,
        accessory: ActionMenuAccessory = .none,
        isDestructive: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.accessory = accessory
        self.isDestructive = isDestructive
        self.action = action
    }

    public var body: some View {
        Button(action: close) {
            ActionMenuRow(title, subtitle: subtitle, icon: icon, accessory: accessory, isDestructive: isDestructive)
        }
        .buttonStyle(.plain)
        .containerValue(\.regularActionMenuItem, ActionMenuItem(title: title, icon: icon, action: action))
    }

    private func close() {
        #if os(iOS)
            if let closePopover {
                closePopover(action)
                return
            }
        #endif
        dismiss()
        action()
    }
}

public struct ActionMenuItem {
    public let title: String
    public let icon: Image
    public let action: () -> Void
}

public struct ActionMenuSoleItem<Content: View, Single: View, Many: View>: View {
    private let content: () -> Content
    private let single: (ActionMenuItem) -> Single
    private let many: () -> Many

    public init(
        @ViewBuilder content: @escaping () -> Content,
        @ViewBuilder single: @escaping (ActionMenuItem) -> Single,
        @ViewBuilder many: @escaping () -> Many
    ) {
        self.content = content
        self.single = single
        self.many = many
    }

    public var body: some View {
        Group(subviews: content()) { subviews in
            let rows = subviews.filter { !$0.containerValues.isMacActionMenuDivider }
            if rows.count == 1, let item = rows[0].containerValues.regularActionMenuItem {
                single(item)
            } else {
                many()
            }
        }
    }
}

public struct ActionMenuDivider: View {
    public init() {}

    public var body: some View {
        Rectangle()
            .fill(Color.regularLine)
            .frame(height: .borderWidthHairline)
            .padding(.horizontal, Metrics.dividerInset)
            .padding(.vertical, Metrics.dividerSpacing)
            .containerValue(\.isMacActionMenuDivider, true)
    }
}

#Preview("Action menu") {
    ActionMenuPanel {
        ActionMenuButton("Open With", icon: IconKit.openInApp, accessory: .submenu) {}
        ActionMenuButton("Download", icon: IconKit.download) {}
        ActionMenuButton("Keep Offline", icon: IconKit.availableOffline) {}
        ActionMenuDivider()
        ActionMenuButton("Rename", icon: IconKit.rename, accessory: .shortcut("↵")) {}
        ActionMenuButton("Duplicate", icon: IconKit.duplicate, accessory: .shortcut("⌘D")) {}
        ActionMenuButton("Extract", subtitle: "Needs a newer server", icon: IconKit.extract) {}.disabled(true)
        ActionMenuButton("Compress", icon: IconKit.archiveDocument) {}
        ActionMenuDivider()
        ActionMenuButton(
            "Move to Trash",
            icon: IconKit.delete,
            accessory: .shortcut("⌘⌫"),
            isDestructive: true
        ) {}
    }
    .background(Color.regularCard)
}

private struct MenuRowChrome: ViewModifier {
    let isHighlighted: Bool
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, Metrics.rowSpacing)
        #if os(iOS)
            .frame(minHeight: Metrics.rowHeight)
        #else
            .regularMinHeight(.medium)
        #endif
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Metrics.rowRadius, style: .continuous)
                    .fill(isHighlighted && isEnabled ? Color.regularMenuHover : Color.clear)
            )
            .contentShape(Rectangle())
            .opacity(isEnabled ? 1 : .opacityDim)
    }
}

extension View {
    func regularContextMenuRow(isHighlighted: Bool) -> some View {
        modifier(MenuRowChrome(isHighlighted: isHighlighted))
    }
}
