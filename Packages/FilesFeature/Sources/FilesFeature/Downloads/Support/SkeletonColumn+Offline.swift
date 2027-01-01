import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

extension SkeletonColumn {
    static func offline(width: CGFloat) -> [Self] {
        let fit = OfflineColumn.fit(width: width)
        return [name(minWidth: BrowseTableMetrics.nameColumnMinWidth)]
            + (fit.shows(.location) ? [location(minWidth: BrowseTableMetrics.listLocationColumnMinWidth)] : [])
            + (fit.shows(.size) ? [size()] : [])
    }
}
