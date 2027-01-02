#if os(macOS)
    import AppKit
    import Dependencies
    import DesignSystem
    @testable import FilesTextViewer
    import SwiftUI
    import Testing
    import TestUtils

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

        @Test("Find opens the find bar, and Esc closes that bar before it closes the preview")
        func escClosesTheFindBarFirst() throws {
            let closed = LockIsolated(0)
            let finder = TextFinder()
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 600, height: 400),
                styleMask: [.titled], backing: .buffered, defer: true
            )
            window.isReleasedWhenClosed = false
            let host = NSHostingView(rootView: CodeEditorView(
                kind: TestKind.text, text: .constant(TestFile.readmeText), isEditable: false,
                onEscape: { closed.withValue { $0 += 1 } }
            ).environment(\.textFinder, finder))
            window.contentView = host
            host.layoutSubtreeIfNeeded()
            let scrollView = try #require(host.firstDescendant(NSScrollView.self))
            let textView = try #require(scrollView.documentView as? NSTextView)

            finder()
            #expect(scrollView.isFindBarVisible)
            let findField = try #require(window.firstResponder as? NSTextView)
            #expect(findField !== textView)
            findField.doCommand(by: #selector(NSResponder.cancelOperation(_:)))
            #expect(!scrollView.isFindBarVisible)
            #expect(closed.value == 0)

            finder()
            window.makeFirstResponder(textView)
            textView.doCommand(by: #selector(NSResponder.cancelOperation(_:)))
            #expect(!scrollView.isFindBarVisible)
            #expect(closed.value == 0)

            textView.doCommand(by: #selector(NSResponder.cancelOperation(_:)))
            #expect(closed.value == 1)
        }
    }

    private extension NSView {
        func firstDescendant<T: NSView>(_: T.Type) -> T? {
            subviews.lazy.compactMap { $0 as? T ?? $0.firstDescendant(T.self) }.first
        }
    }
#endif
