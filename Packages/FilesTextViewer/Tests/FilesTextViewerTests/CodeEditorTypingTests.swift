#if os(iOS)
    @testable import FilesTextViewer
    import Testing
    import UIKit

    @MainActor
    struct CodeEditorTypingTests {
        @Test("The keyboard changes nothing that is typed into a file")
        func theKeyboardLeavesCodeAlone() {
            let editor = CodeEditorView.makeTextView()

            #expect(editor.smartQuotesType == .no)
            #expect(editor.smartDashesType == .no)
            #expect(editor.smartInsertDeleteType == .no)
            #expect(editor.autocorrectionType == .no)
            #expect(editor.autocapitalizationType == .none)
            #expect(editor.spellCheckingType == .no)
        }
    }
#endif
