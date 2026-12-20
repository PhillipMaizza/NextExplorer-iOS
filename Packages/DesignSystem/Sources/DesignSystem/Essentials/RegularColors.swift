import SwiftUI

private enum ChromeConstants {
    static let chromeButtonOpacity: Double = 0.055
    static let chromeHoverOpacity: Double = 0.045
    static let hairlineShadowOpacity: Double = 0.06
    static let menuHoverOpacity: Double = 0.09
}

public extension Color {
    static let regularChrome = Color("RegularChrome", bundle: .module)
    static let regularSelection = Color("RegularSelection", bundle: .module)
    static let regularRow = Color("RegularRow", bundle: .module)
    static let regularChromeText = Color("RegularChromeText", bundle: .module)
    static let regularChromeSecondary = Color("RegularChromeSecondary", bundle: .module)
    static let regularChromeButton = Color.regularChromeText.opacity(ChromeConstants.chromeButtonOpacity)
    static let regularChromeHover = Color.regularChromeText.opacity(ChromeConstants.chromeHoverOpacity)
    static let regularMenuHover = Color.regularChromeText.opacity(ChromeConstants.menuHoverOpacity)
    static let regularCard = Color("RegularCard", bundle: .module)
    static let regularLine = Color("RegularLine", bundle: .module)
    static let regularRaisedLine = Color("RegularRaisedLine", bundle: .module)
    static let regularSegment = Color("RegularSegment", bundle: .module)
    static let regularField = Color("RegularField", bundle: .module)
    static let regularCardShadow = Color.black.opacity(ChromeConstants.hairlineShadowOpacity)
}

struct DisabledDim: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        content
            .opacity(isEnabled ? 1 : Double.opacityDim)
            .animation(DSMotion.stateFade, value: isEnabled)
    }
}

public extension View {
    func regularDisabledDim() -> some View {
        modifier(DisabledDim())
    }
}

public extension Color {
    static let regularTagGreen = Color("RegularTagGreen", bundle: .module)
    static let regularTagGreenFill = Color("RegularTagGreenFill", bundle: .module)
    static let regularTagRed = Color("RegularTagRed", bundle: .module)
    static let regularTagRedFill = Color("RegularTagRedFill", bundle: .module)
    static let regularTagAmber = Color("RegularTagAmber", bundle: .module)
    static let regularTagAmberFill = Color("RegularTagAmberFill", bundle: .module)
    static let regularTagGray = Color("RegularTagGray", bundle: .module)
    static let regularTagGrayFill = Color("RegularTagGrayFill", bundle: .module)
    static let regularButtonRaised = Color("RegularButtonRaised", bundle: .module)
    static let regularRaisedSurface = Color("RegularRaisedSurface", bundle: .module)
    static let regularTagBlue = Color("RegularTagBlue", bundle: .module)
    static let regularTagBlueFill = Color("RegularTagBlueFill", bundle: .module)
    static let regularChromeTertiary = Color("RegularChromeTertiary", bundle: .module)
    static let regularChromeDisabled = Color.regularChromeSecondary.opacity(.opacityMuted)
    #if os(macOS)
        static let regularFocusRing = Color(nsColor: .keyboardFocusIndicatorColor)
    #else
        static let regularFocusRing = Color.accentText
    #endif
}

public extension ColorScheme {
    var cardFill: Color {
        self == .light ? .regularChromeButton : .backgroundSecondary
    }

    func surfaceFill(isRegular: Bool) -> Color {
        isRegular ? cardFill : .backgroundSecondary
    }

    func gridTileFill(isRegular: Bool) -> Color {
        #if os(macOS)
            cardFill
        #else
            if self == .light {
                surfaceFill(isRegular: isRegular)
            } else {
                Color.primaryDS.opacity(.opacitySelection)
            }
        #endif
    }
}
