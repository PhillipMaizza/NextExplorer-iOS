#if os(macOS)
    import AppKit
    import CoreModels
    @testable import FilesFeature
    import FilesSupportTestSupport
    import SwiftUI
    import Testing
    import TestUtils

    @MainActor
    struct MacItemPeekTests {
        @Test("The list is read only while an item is peeked at", arguments: [(false, 0), (true, 1)])
        func readsTheListOnlyWhilePeeking(isPeeking: Bool, reads: Int) {
            let item = BrowseFixtures.file(TestFile.aText)
            var count = 0
            let peek = MacItemPeek(
                item: item,
                items: {
                    count += 1
                    return [item]
                },
                isPeeking: .constant(isPeeking),
                serverURL: TestHost.serverURL,
                shouldShowThumbnails: false,
                showsHiddenFiles: false,
                onSelect: { _ in },
                more: { _ in EmptyView() }
            )

            NSHostingView(rootView: Color.clear.modifier(peek)).layoutSubtreeIfNeeded()

            #expect(count == reads)
        }
    }
#endif
