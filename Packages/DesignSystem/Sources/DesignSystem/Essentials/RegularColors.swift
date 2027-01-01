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

public extension Color {
    static let regularTagGray = Color("RegularTagGray", bundle: .module)
    static let regularTagGrayFill = Color("RegularTagGrayFill", bundle: .module)
    static let regularButtonRaised = Color("RegularButtonRaised", bundle: .module)
    static let regularRaisedSurface = Color("RegularRaisedSurface", bundle: .module)
    static let regularTagBlue = Color("RegularTagBlue", bundle: .module)
    static let regularChromeDisabled = Color.secondaryDS.opacity(.opacityMuted)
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
            if self == .light || !isRegular {
                surfaceFill(isRegular: isRegular)
            } else {
                Color.primaryDS.opacity(.opacitySelection)
            }
        #endif
    }
}
