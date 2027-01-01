#if os(macOS)
    import AppKit
    import Dependencies
    @testable import FilesTextViewer
    import SwiftUI
    import Testing

    @MainActor
    struct MacCodeEditorViewTests {
        @Test("Esc in the editor closes the preview instead of completing a word")
        func escInTheEditorClosesThePreviewInsteadOfCompletingAWord() {
            let coordinator = CodeEditorView.Coordinator(text: .constant(""))
            let closed = LockIsolated(0)
            coordinator.onEscape = { closed.withValue { $0 += 1 } }
            let textView = NSTextView()

            #expect(coordinator.textView(textView, doCommandBy: #selector(NSResponder.cancelOperation(_:))))
            #expect(!coordinator.textView(textView, doCommandBy: #selector(NSResponder.insertNewline(_:))))
            #expect(closed.value == 1)
        }
    }
#endif
