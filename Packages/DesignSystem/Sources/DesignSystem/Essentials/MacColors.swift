import SwiftUI

private enum ChromeConstants {
    static let chromeButtonOpacity: Double = 0.055
    static let chromeHoverOpacity: Double = 0.045
    static let hairlineShadowOpacity: Double = 0.06
    static let menuHoverOpacity: Double = 0.09
}

public extension Color {
    static let macChrome = Color("MacChrome", bundle: .module)
    static let macSelection = Color("MacSelection", bundle: .module)
    static let macRow = Color("MacRow", bundle: .module)
    static let macChromeText = Color("MacChromeText", bundle: .module)
    static let macChromeSecondary = Color("MacChromeSecondary", bundle: .module)
    static let macChromeButton = Color.macChromeText.opacity(ChromeConstants.chromeButtonOpacity)
    static let macChromeHover = Color.macChromeText.opacity(ChromeConstants.chromeHoverOpacity)
    static let macMenuHover = Color.macChromeText.opacity(ChromeConstants.menuHoverOpacity)
    static let macCard = Color("MacCard", bundle: .module)
    static let macLine = Color("MacLine", bundle: .module)
    static let macSegment = Color("MacSegment", bundle: .module)
    static let macField = Color("MacField", bundle: .module)
    static let macCardShadow = Color.black.opacity(ChromeConstants.hairlineShadowOpacity)
}

private enum Constants {
    static let disabledTextOpacity: Double = 0.6
}

enum DSOpacity {
    static let disabled: Double = 0.4
}

struct DisabledDim: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        content
            .opacity(isEnabled ? 1 : DSOpacity.disabled)
            .animation(DSMotion.stateFade, value: isEnabled)
    }
}

public extension View {
    func macDisabledDim() -> some View {
        modifier(DisabledDim())
    }
}

public extension Color {
    static let macTagGreen = Color("MacTagGreen", bundle: .module)
    static let macTagGreenFill = Color("MacTagGreenFill", bundle: .module)
    static let macTagRed = Color("MacTagRed", bundle: .module)
    static let macTagRedFill = Color("MacTagRedFill", bundle: .module)
    static let macTagAmber = Color("MacTagAmber", bundle: .module)
    static let macTagAmberFill = Color("MacTagAmberFill", bundle: .module)
    static let macTagGray = Color("MacTagGray", bundle: .module)
    static let macTagGrayFill = Color("MacTagGrayFill", bundle: .module)
    static let macButtonRaised = Color("MacButtonRaised", bundle: .module)
    static let macRaisedSurface = Color("MacRaisedSurface", bundle: .module)
    static let macTagBlue = Color("MacTagBlue", bundle: .module)
    static let macTagBlueFill = Color("MacTagBlueFill", bundle: .module)
    static let macChromeTertiary = Color("MacChromeTertiary", bundle: .module)
    static let macChromeDisabled = Color.macChromeSecondary.opacity(Constants.disabledTextOpacity)
    #if os(macOS)
        static let macFocusRing = Color(nsColor: .keyboardFocusIndicatorColor)
    #else
        static let macFocusRing = Color.accentText
    #endif
}

public extension ColorScheme {
    var cardFill: Color {
        self == .light ? .macChromeButton : .backgroundSecondary
    }
}
