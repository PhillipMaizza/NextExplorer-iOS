#if os(iOS)
    import DesignSystem
    import FilesSupport
    import Localization

    enum SearchPadColumn: Hashable {
        case name
        case location

        static var tableColumns: [RegularTableColumn<Self>] {
            [
                RegularTableColumn(
                    id: name,
                    title: L10n.Sort.name,
                    width: .flexible(min: BrowseTableMetrics.searchNameColumnMinWidth)
                ),
                RegularTableColumn(
                    id: location,
                    title: L10n.FileInfo.rowLocation,
                    width: .flexible(min: BrowseTableMetrics.searchLocationColumnMinWidth)
                ),
            ]
        }
    }
#endif
