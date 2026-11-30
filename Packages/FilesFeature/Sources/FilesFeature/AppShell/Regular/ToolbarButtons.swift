import DesignSystem
import SwiftUI

private enum Constants {
    static let iconSize: CGFloat = .size18
    #if os(macOS)
        static let buttonSize: CGFloat = .size40
    #else
        static let buttonSize: CGFloat = .size44
    #endif
}

enum ToolbarMetrics {
    static let gap: CGFloat = .space8
    static let appearScale: CGFloat = 0.6
    static let buttonSize: CGFloat = Constants.buttonSize
}

struct ToolbarCircleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Color.macChromeText)
            .frame(width: Constants.buttonSize, height: Constants.buttonSize)
            .background(Circle().fill(configuration.isPressed ? Color.macChromeHover : Color.macChromeButton))
            .contentShape(Circle())
            .macDisabledDim()
    }
}

extension ButtonStyle where Self == ToolbarCircleButtonStyle {
    static var toolbarCircle: ToolbarCircleButtonStyle {
        ToolbarCircleButtonStyle()
    }
}

#if os(macOS)
    extension ToolbarContent {
        @ToolbarContentBuilder
        func macPlainToolbarItem() -> some ToolbarContent {
            if #available(macOS 26.0, *) {
                sharedBackgroundVisibility(.hidden)
            } else {
                self
            }
        }
    }
#endif

extension Image {
    func toolbarGlyph() -> some View {
        iconFrame(Constants.iconSize)
    }
}

#Preview("Toolbar buttons") {
    HStack(spacing: ToolbarMetrics.gap) {
        Button {} label: { IconKit.macToolbarBack.toolbarGlyph() }
        Button {} label: { IconKit.macToolbarForward.toolbarGlyph() }
            .disabled(true)
    }
    .buttonStyle(.toolbarCircle)
    .padding()
    .background(Color.macChrome)
}
