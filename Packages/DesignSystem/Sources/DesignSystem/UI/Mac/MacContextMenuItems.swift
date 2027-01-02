#if os(macOS)
    import SwiftUI

    private typealias Metrics = ActionMenuMetrics

    public struct MacSubmenu<Label: View, Content: View>: View {
        @ViewBuilder let content: () -> Content
        @ViewBuilder let label: () -> Label
        @Environment(\.macContextMenuDepth) private var depth
        @Environment(\.self) private var environment
        @State private var frame = CGRect.zero

        public init(@ViewBuilder content: @escaping () -> Content, @ViewBuilder label: @escaping () -> Label) {
            self.content = content
            self.label = label
        }

        public var body: some View {
            if let depth {
                MacSubmenuRowContent(label: label())
                    .macContextMenuKeyRow(isSubmenu: true) { open(depth: depth) } onHover: { isOver in
                        if isOver {
                            open(depth: depth)
                        }
                    }
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame = $0 }
                    .onTapGesture { open(depth: depth) }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { open(depth: depth) }
            } else {
                Menu(content: content, label: label)
            }
        }

        private func open(depth: Int) {
            MacContextMenuPresenter.shared.showSubmenu(
                MacContextMenuPanel(depth: depth + 1, content: content),
                environment: environment,
                depth: depth + 1,
                rowFrame: frame
            )
        }
    }

    public extension MacSubmenu where Label == Text {
        init(_ title: String, @ViewBuilder content: @escaping () -> Content) {
            self.init(content: content) { Text(title) }
        }
    }

    public struct MacShareMenuItem<Label: View>: View {
        let url: URL
        @ViewBuilder let label: () -> Label
        @Environment(\.macContextMenuDepth) private var depth

        public init(item url: URL, @ViewBuilder label: @escaping () -> Label) {
            self.url = url
            self.label = label
        }

        public var body: some View {
            if depth != nil {
                Button(action: { MacContextMenuPresenter.shared.share([url]) }, label: label)
            } else {
                ShareLink(item: url, label: label)
            }
        }
    }

    public struct MacContextMenuPanel<Content: View>: View {
        var depth = 0
        @ViewBuilder let content: () -> Content

        public init(depth: Int = 0, @ViewBuilder content: @escaping () -> Content) {
            self.depth = depth
            self.content = content
        }

        public var body: some View {
            VStack(alignment: .leading, spacing: .zero) {
                Group(sections: content()) { sections in
                    let filled = sections.filter { !$0.content.isEmpty }
                    ForEach(Array(filled.enumerated()), id: \.element.id) { index, section in
                        let start = filled[..<index].reduce(0) { $0 + $1.content.count }
                        if index > 0 {
                            ActionMenuDivider()
                        }
                        ForEach(Array(section.content.enumerated()), id: \.element.id) { offset, row in
                            row.environment(\.macContextMenuRowIndex, start + offset)
                        }
                    }
                }
            }
            .padding(Metrics.padding)
            .frame(width: Metrics.width)
            .buttonStyle(MacContextMenuButtonStyle())
            .labelStyle(MacContextMenuLabelStyle())
            .menuStyle(MacContextSubmenuStyle())
            .environment(\.macContextMenuDepth, depth)
            .background(Color.regularCard, in: RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous)
                    .strokeBorder(Color.regularLine)
            }
        }
    }

    private struct MacContextMenuButtonStyle: PrimitiveButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            MacContextMenuButtonRow(configuration: configuration)
        }
    }

    private struct MacContextMenuButtonRow: View {
        let configuration: PrimitiveButtonStyleConfiguration
        @Environment(\.macContextMenuDepth) private var depth
        @Environment(\.regularMenuShortcut) private var shortcut

        var body: some View {
            Button(role: configuration.role, action: activate) {
                HStack(spacing: .zero) {
                    configuration.label
                    if let shortcut {
                        Text(shortcut.glyphs)
                            .type(.body3(.regular))
                            .foregroundStyle(Color.secondaryDS)
                    }
                }
                .foregroundStyle(configuration.role.menuTextColor)
                .macContextMenuKeyRow(action: activate) { isOver in
                    if isOver, let depth {
                        MacContextMenuPresenter.shared.closeSubmenus(from: depth + 1)
                    }
                }
            }
            .buttonStyle(DSPressableButtonStyle())
        }

        private func activate() {
            MacContextMenuPresenter.shared.close()
            DispatchQueue.main.async { configuration.trigger() }
        }
    }

    private struct MacContextMenuKeyRow: ViewModifier {
        let isSubmenu: Bool
        let action: () -> Void
        let onHover: (Bool) -> Void
        @Environment(MacContextMenuKeys.self) private var keys: MacContextMenuKeys?
        @Environment(\.macContextMenuRowIndex) private var index
        @Environment(\.regularMenuShortcut) private var shortcut
        @Environment(\.isEnabled) private var isEnabled
        @State private var isHovered = false

        private var isHighlighted: Bool {
            guard let keys, let index else { return isHovered }
            return keys.highlighted == index
        }

        func body(content: Content) -> some View {
            content
                .regularContextMenuRow(isHighlighted: isHighlighted)
                .regularDisabledDim()
                .onHover { isOver in
                    isHovered = isOver
                    if let index {
                        keys?.hover(index, isOver: isOver)
                    }
                    onHover(isOver)
                }
                .onAppear(perform: register)
                .onChange(of: isEnabled, register)
                .onDisappear {
                    if let index {
                        keys?.unregister(index)
                    }
                }
        }

        private func register() {
            if let index {
                keys?.register(
                    index, isEnabled: isEnabled, isSubmenu: isSubmenu, shortcut: shortcut, action: action
                )
            }
        }
    }

    private extension View {
        func macContextMenuKeyRow(
            isSubmenu: Bool = false,
            action: @escaping () -> Void,
            onHover: @escaping (Bool) -> Void
        ) -> some View {
            modifier(MacContextMenuKeyRow(isSubmenu: isSubmenu, action: action, onHover: onHover))
        }
    }

    private struct MacContextMenuLabelStyle: LabelStyle {
        func makeBody(configuration: Configuration) -> some View {
            HStack(spacing: Metrics.rowSpacing) {
                configuration.icon
                    .font(.system(size: Metrics.rowIconSize))
                    .frame(width: Metrics.rowIconSize, height: Metrics.rowIconSize)
                configuration.title
                    .type(.body2(.regular))
                    .lineLimit(1)
                Spacer(minLength: .space12)
            }
        }
    }

    private struct MacContextSubmenuStyle: MenuStyle {
        func makeBody(configuration: Configuration) -> some View {
            Menu(configuration)
                .menuStyle(.button)
                .buttonStyle(MacContextSubmenuButtonStyle())
                .menuIndicator(.hidden)
        }
    }

    private struct MacContextSubmenuButtonStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            MacContextSubmenuRow(label: configuration.label)
        }
    }

    private struct MacContextSubmenuRow: View {
        let label: ButtonStyleConfiguration.Label
        @State private var isHovered = false

        var body: some View {
            MacSubmenuRowContent(label: label)
                .regularContextMenuRow(isHighlighted: isHovered)
                .regularDisabledDim()
                .onHover { isHovered = $0 }
        }
    }

    private struct MacSubmenuRowContent<Label: View>: View {
        let label: Label

        var body: some View {
            HStack(spacing: .zero) {
                label
                Spacer(minLength: .space12)
                IconKit.chevronRight
                    .iconFrame(Metrics.chevronSize)
                    .foregroundStyle(Color.secondaryDS)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(Color.primaryDS)
        }
    }

    #Preview("Context menu panel") {
        MacContextMenuPanel {
            Section {
                Button {} label: { Label { Text(verbatim: "Open") } icon: { IconKit.open } }
                    .regularMenuShortcut(KeyboardShortcut("o"))
                Button {} label: { Label { Text(verbatim: "Get Info") } icon: { IconKit.info } }
                    .regularMenuShortcut(KeyboardShortcut("i"))
            }
            Section {
                Menu {
                    Button {} label: { Label { Text(verbatim: "Preview") } icon: { IconKit.eye } }
                } label: {
                    Label { Text(verbatim: "Open With") } icon: { IconKit.openInApp }
                }
                Button {} label: { Label { Text(verbatim: "Rename") } icon: { IconKit.rename } }
                    .disabled(true)
            }
            Section {
                MacSubmenu("3 Dec 2026 at 09:12") {
                    Button {} label: { Text(verbatim: "Restore") }
                }
            }
            Section {
                Button(role: .destructive) {} label: { Label { Text(verbatim: "Delete") } icon: { IconKit.delete } }
                    .regularMenuShortcut(KeyboardShortcut(.delete))
            }
        }
        .padding(.space24)
    }

    extension ButtonRole? {
        var menuTextColor: Color {
            self == .destructive ? Color.negativeText : .primaryDS
        }
    }
#endif
