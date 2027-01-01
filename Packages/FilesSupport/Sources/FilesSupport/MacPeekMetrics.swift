#if os(macOS)
    import CoreModels
    import DesignSystem
    import SwiftUI

    public enum MacPeekMetrics {
        public static let maxWidth: CGFloat = 880
        public static let maxHeight: CGFloat = 760
        public static let margin: CGFloat = .space32
        public static let radius: CGFloat = .radiusLarge
        public static let iconSize: CGFloat = .size40
        public static let columns = 4
        public static let tileAspect: CGFloat = 4.0 / 3.0
        public static let dimmedOpacity: Double = .opacityMuted
        public static let previewWidth: CGFloat = 840
        public static let previewHeight: CGFloat = 560
        public static let shadowOpacity: Double = 0.35
        public static let shadowRadius: CGFloat = 45
        public static let shadowOffset: CGFloat = 30
        static let scrimDarkOpacity: Double = 0.55
        static let scrimLightOpacity: Double = 0.28
        public static let zoomScale: CGFloat = 0.94
        public static let byteLimit: Int64 = .init(100 * ByteSize.mebibyte)

        public static func scrimOpacity(for colorScheme: ColorScheme) -> Double {
            colorScheme == .dark ? scrimDarkOpacity : scrimLightOpacity
        }
    }
#endif
