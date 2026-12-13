#if os(macOS)
    import DesignSystem
    import SwiftUI

    enum MacPeekMetrics {
        static let maxWidth: CGFloat = 880
        static let maxHeight: CGFloat = 760
        static let margin: CGFloat = .space32
        static let radius: CGFloat = .radiusLarge
        static let iconSize: CGFloat = .size40
        static let columns = 4
        static let tileAspect: CGFloat = 4.0 / 3.0
        static let dimmedOpacity: Double = 0.6
        static let previewWidth: CGFloat = 840
        static let previewHeight: CGFloat = 560
        static let shadowOpacity: Double = 0.35
        static let shadowRadius: CGFloat = 45
        static let shadowOffset: CGFloat = 30
        static let scrimDarkOpacity: Double = 0.55
        static let scrimLightOpacity: Double = 0.28
        static let zoomScale: CGFloat = 0.94

        static func scrimOpacity(for colorScheme: ColorScheme) -> Double {
            colorScheme == .dark ? scrimDarkOpacity : scrimLightOpacity
        }
    }
#endif
