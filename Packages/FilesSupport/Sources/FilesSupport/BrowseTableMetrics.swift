import DesignSystem
import SwiftUI

public enum BrowseTableMetrics {
    public static let iconSize: CGFloat = .size20
    #if os(macOS)
        public static let nameLineLimit: Int? = 1
        public static let dateColumnWidth: CGFloat = 160
    #else
        public static let nameLineLimit: Int? = nil
        public static let dateColumnWidth: CGFloat = 148
    #endif
    public static let tileSize: CGFloat = .size32
    static let tileRadius: CGFloat = .radiusSmall
    static let thumbnailMaxPixels: CGFloat = .size96
    static let playGlyphSize: CGFloat = 10
    static let playGlyphShadow: CGFloat = 1
    public static let badgeSize: CGFloat = .size12
    public static let cutRowOpacity: Double = .opacityHalf
    public static let nameColumnMinWidth: CGFloat = 220
    public static let nameColumnCompactWidth: CGFloat = 120
    public static let sizeColumnWidth: CGFloat = 90
    public static let kindColumnWidth: CGFloat = 90
    public static let kindColumnMaxWidth: CGFloat = 140
    public static let listLocationColumnMinWidth: CGFloat = 200
    public static let searchNameColumnMinWidth: CGFloat = 260
    public static let searchLocationColumnMinWidth: CGFloat = 160
}
