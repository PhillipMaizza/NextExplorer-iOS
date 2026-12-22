#if os(macOS)
    import AppKit
    @testable import FilesSupport
    import SwiftUI
    import Testing
    import TestUtils

    @MainActor
    struct FileRowViewTests {
        private func height(subtitle: String, shouldWrapText: Bool) -> CGFloat {
            NSHostingView(
                rootView: FileRowView(
                    name: TestFolder.docs,
                    isDirectory: true,
                    subtitle: subtitle,
                    shouldWrapText: shouldWrapText
                )
                .frame(width: 400)
            ).fittingSize.height
        }

        @Test("A row that wraps shows both lines of its subtitle, as the trash needs for where an item was")
        func wrappingRowKeepsBothLines() {
            let oneLine = height(subtitle: "48 MB", shouldWrapText: true)
            #expect(height(subtitle: "48 MB\nDocuments", shouldWrapText: true) > oneLine)
            #expect(height(subtitle: "48 MB\nDocuments", shouldWrapText: false) == oneLine)
        }
    }
#endif
