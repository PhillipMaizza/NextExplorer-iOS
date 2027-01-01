import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

extension SkeletonColumn {
    static func favorites(width: CGFloat) -> [Self] {
        let fit = FavoriteColumn.fit(width: width)
        return [name(minWidth: BrowseTableMetrics.nameColumnMinWidth)] + (fit.shows(.location)
            ? [location(minWidth: BrowseTableMetrics.listLocationColumnMinWidth)]
            : [])
    }
}
