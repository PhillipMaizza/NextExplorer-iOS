#if os(iOS)
    @testable import FilesFeature
    import Testing

    struct TouchMenuSliceTests {
        @Test
        func addToFavoritesShowsTwoEntriesEachSideAcrossDividers() {
            #expect(TouchMenuAction.favorite.menuSlice == [
                .gap,
                .action(.offline),
                .action(.favorite),
                .gap,
                .action(.delete),
            ])
        }

        @Test
        func createShareLinkSitsBetweenItsDividers() {
            #expect(TouchMenuAction.shareLink.menuSlice == [
                .action(.copyTo),
                .gap,
                .action(.shareLink),
                .gap,
                .action(.offline),
            ])
        }

        @Test
        func availableOfflineKeepsItsSectionNeighbour() {
            #expect(TouchMenuAction.offline.menuSlice == [
                .action(.shareLink),
                .gap,
                .action(.offline),
                .action(.favorite),
                .gap,
            ])
        }

        @Test
        func firstAndLastActionsClampAtTheMenuEdges() {
            #expect(TouchMenuAction.getInfo.menuSlice == [
                .action(.getInfo),
                .gap,
                .action(.rename),
            ])
            #expect(TouchMenuAction.delete.menuSlice == [
                .action(.favorite),
                .gap,
                .action(.delete),
            ])
        }
    }
#endif
