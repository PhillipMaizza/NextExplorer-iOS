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

public enum ToolbarMetrics {
    public static let gap: CGFloat = .space8
    public static let appearScale: CGFloat = 0.6
    static let buttonSize: CGFloat = Constants.buttonSize
}

public struct ToolbarCircleButtonStyle: ButtonStyle {
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Color.regularChromeText)
            .frame(width: Constants.buttonSize, height: Constants.buttonSize)
            .background(Circle().fill(configuration.isPressed ? Color.regularChromeHover : Color.regularChromeButton))
            .contentShape(Circle())
            .regularDisabledDim()
            .pressScale(configuration.isPressed)
    }
}

public extension ButtonStyle where Self == ToolbarCircleButtonStyle {
    static var toolbarCircle: ToolbarCircleButtonStyle {
        ToolbarCircleButtonStyle()
    }
}

public extension View {
    @ViewBuilder
    func plainToolbarItem(placement: ToolbarItemPlacement, @ViewBuilder content: () -> some View) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            toolbar { ToolbarItem(placement: placement, content: content).sharedBackgroundVisibility(.hidden) }
        } else {
            toolbar { ToolbarItem(placement: placement, content: content) }
        }
    }
}

public extension Image {
    func toolbarGlyph() -> some View {
        resizable()
            .scaledToFit()
            .frame(width: Constants.iconSize, height: Constants.iconSize)
    }
}

#Preview("Toolbar buttons") {
    HStack(spacing: ToolbarMetrics.gap) {
        Button {} label: { IconKit.regularToolbarBack.toolbarGlyph() }
        Button {} label: { IconKit.regularToolbarForward.toolbarGlyph() }
            .disabled(true)
    }
    .buttonStyle(.toolbarCircle)
    .padding()
    .background(Color.regularChrome)
}
