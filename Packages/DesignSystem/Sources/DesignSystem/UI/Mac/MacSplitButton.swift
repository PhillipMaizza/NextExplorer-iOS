#if os(macOS)
    import Localization
    import SwiftUI

    public struct MacSplitButton<Label: View, Items: View>: View {
        private let menuLabel: String
        private let action: () -> Void
        private let label: Label
        private let items: () -> Items

        public init(
            menuLabel: String,
            action: @escaping () -> Void,
            @ViewBuilder label: () -> Label,
            @ViewBuilder items: @escaping () -> Items
        ) {
            self.menuLabel = menuLabel
            self.action = action
            self.label = label()
            self.items = items
        }

        public var body: some View {
            HStack(spacing: .borderWidthHairline) {
                Button(action: action) { label }
                    .buttonStyle(MacSplitHalfStyle(padding: DSButtonSize.medium.pointerPadding))
                Menu(content: items) {
                    IconKit.chevronDown
                        .imageScale(.small)
                        .fontWeight(.semibold)
                }
                .menuStyle(.button)
                .buttonStyle(MacSplitHalfStyle(padding: .space12))
                .menuIndicator(.hidden)
                .fixedSize()
                .accessibilityLabelWithTooltip(menuLabel)
            }
            .clipShape(ButtonShape.pill)
        }
    }

    private struct MacSplitHalfStyle: ButtonStyle {
        let padding: CGFloat
        @Environment(\.isEnabled) private var isEnabled

        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .type(DSButtonSize.medium.textType)
                .lineLimit(1)
                .foregroundStyle(DSButtonStyle.primary.labelColor(isEnabled: isEnabled))
                .padding(.horizontal, padding)
                .regularMinHeight(DSButtonSize.medium.pointerHeight)
                .background(DSButtonStyle.primary.backgroundColor(isEnabled: isEnabled))
                .modifier(ButtonInteraction(
                    shape: Rectangle(),
                    isPressed: configuration.isPressed,
                    scalesOnPress: false,
                    disabledOpacity: DSButtonStyle.primary.disabledOpacity
                ))
        }
    }

    #Preview("Split button") {
        VStack(spacing: .space16) {
            MacSplitButton(menuLabel: L10n.Common.more, action: {}) {
                Text(verbatim: "Open in Archive Utility")
            } items: {
                Button {} label: { Text(verbatim: "The Unarchiver") }
            }
            MacSplitButton(menuLabel: L10n.Common.more, action: {}) {
                Text(verbatim: "Open in Preview")
            } items: {
                Button {} label: { Text(verbatim: "Pixelmator Pro") }
            }
            .disabled(true)
        }
        .padding(.space24)
        .background(Color.regularCard)
    }
#endif
