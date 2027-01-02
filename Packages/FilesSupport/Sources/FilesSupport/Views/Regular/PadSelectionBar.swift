#if os(iOS)
    import DesignSystem
    import SwiftUI

    private enum Metrics {
        static let icon: CGFloat = .size24
    }

    private extension EnvironmentValues {
        @Entry var showsSelectionBarTitles = true
    }

    public struct PadSelectionBar<Content: View>: View {
        @ViewBuilder let content: Content

        public init(@ViewBuilder content: () -> Content) {
            self.content = content()
        }

        public var body: some View {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: .space8) { content }
                HStack(spacing: .space8) { content }
                    .environment(\.showsSelectionBarTitles, false)
            }
            .padding(.space12)
            .background(
                Capsule()
                    .fill(Color.regularCard)
                    .elevation(.bar)
            )
            .overlay(Capsule().strokeBorder(Color.regularLine, lineWidth: .borderWidthHairline))
            .padding(.bottom, .space24)
            .transition(.dsSlide(from: .bottom))
        }
    }

    public struct PadSelectionBarItem: View {
        public static let width: CGFloat = .size72

        let title: String
        let icon: Image
        var role: ButtonRole?
        let action: () -> Void

        public init(_ title: String, _ icon: Image, role: ButtonRole? = nil, action: @escaping () -> Void) {
            self.title = title
            self.icon = icon
            self.role = role
            self.action = action
        }

        public var body: some View {
            Button(role: role, action: action) {
                PadSelectionBarLabel(title: title, icon: icon, isDestructive: role == .destructive)
            }
            .buttonStyle(.plain)
        }
    }

    public struct PadSelectionBarLabel: View {
        public init(title: String, icon: Image, isDestructive: Bool = false) {
            self.title = title

            self.icon = icon

            self.isDestructive = isDestructive
        }

        let title: String
        let icon: Image
        var isDestructive = false
        @Environment(\.showsSelectionBarTitles) private var showsTitles

        public var body: some View {
            VStack(spacing: .space8) {
                icon
                    .resizable()
                    .scaledToFit()
                    .frame(width: Metrics.icon, height: Metrics.icon)
                if showsTitles {
                    Text(title)
                        .type(.body2(.regular))
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .foregroundStyle(isDestructive ? Color.negative : Color.regularChromeText)
            .padding(.horizontal, .space8)
            .frame(minWidth: PadSelectionBarItem.width)
            .contentShape(Rectangle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
        }
    }

    #Preview("Selection bar") {
        PadSelectionBar {
            PadSelectionBarItem("Copy", IconKit.copy) {}
            PadSelectionBarItem("Delete", IconKit.delete, role: .destructive) {}
        }
        .padding()
        .background(Color.regularChrome)
        .regularPalette()
    }
#endif
