#if os(iOS)
    import DesignSystem
    import Runestone
    import SwiftUI
    import TreeSitterBashRunestone
    import TreeSitterCPPRunestone
    import TreeSitterCRunestone
    import TreeSitterCSharpRunestone
    import TreeSitterCSSRunestone
    import TreeSitterGoRunestone
    import TreeSitterHTMLRunestone
    import TreeSitterJavaRunestone
    import TreeSitterJavaScriptRunestone
    import TreeSitterJSONRunestone
    import TreeSitterMarkdownRunestone
    import TreeSitterPHPRunestone
    import TreeSitterPythonRunestone
    import TreeSitterRubyRunestone
    import TreeSitterRustRunestone
    import TreeSitterSCSSRunestone
    import TreeSitterSQLRunestone
    import TreeSitterSwiftRunestone
    import TreeSitterTOMLRunestone
    import TreeSitterTSXRunestone
    import TreeSitterTypeScriptRunestone
    import TreeSitterYAMLRunestone

    /// The `TreeSitterLanguage` that renders a `FileItem.kind`; `nil` falls back to plain,
    /// unhighlighted text (still fully editable).
    enum CodeEditorLanguage {
        static func language(forKind kind: String) -> TreeSitterLanguage? {
            guard let language = CodeLanguage(kind: kind) else { return nil }
            return switch language {
            case .json: .json
            case .javaScript: .javaScript
            case .typeScript: .typeScript
            case .tsx: .tsx
            case .html: .html
            case .css: .css
            case .scss: .scss
            case .python: .python
            case .ruby: .ruby
            case .php: .php
            case .go: .go
            case .rust: .rust
            case .java: .java
            case .c: .c
            case .cpp: .cpp
            case .cSharp: .cSharp
            case .sql: .sql
            case .yaml: .yaml
            case .toml: .toml
            case .markdown: .markdown
            case .bash: .bash
            case .swift: .swift
            }
        }
    }

    /// Wraps Runestone's `TextView` (a `UIScrollView` subclass, not a `UITextView`) to get real
    /// tree sitter syntax highlighting for code/text kinds; plain SwiftUI `TextEditor` has no
    /// concept of syntax highlighting at all.
    public struct CodeEditorView: UIViewRepresentable {
        let kind: String
        @Binding var text: String
        let isEditable: Bool
        /// Room for bars floating over the editor: the text starts below them and scrolls under.
        var contentInsets: UIEdgeInsets = .zero
        /// A tap while reading (the gallery shows and hides its bars); editing keeps taps for the cursor.
        var onTap: (() -> Void)?

        public init(
            kind: String,
            text: Binding<String>,
            isEditable: Bool,
            contentInsets: UIEdgeInsets = .zero,
            onTap: (() -> Void)? = nil
        ) {
            self.kind = kind
            _text = text
            self.isEditable = isEditable
            self.contentInsets = contentInsets
            self.onTap = onTap
        }

        static func makeTextView() -> TextView {
            let view = TextView()
            view.smartQuotesType = .no
            view.smartDashesType = .no
            view.smartInsertDeleteType = .no
            view.autocorrectionType = .no
            view.autocapitalizationType = .none
            view.spellCheckingType = .no
            view.isFindInteractionEnabled = true
            return view
        }

        public func makeUIView(context: Context) -> TextView {
            let view = Self.makeTextView()
            view.semanticContentAttribute = .forceLeftToRight
            view.contentInsetAdjustmentBehavior = .never
            Self.apply(contentInsets, to: view)
            view.textContainerInset.right = .space16
            let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tapped))
            tap.cancelsTouchesInView = false
            tap.delegate = context.coordinator
            view.addGestureRecognizer(tap)
            context.coordinator.onTap = onTap
            context.coordinator.view = view
            view.editorDelegate = context.coordinator
            view.backgroundColor = .clear
            view.showLineNumbers = true
            view.gutterLeadingPadding = .space16
            view.gutterTrailingPadding = .space16
            view.isEditable = isEditable
            context.coordinator.applyDocument(text: text, kind: kind, to: view)
            return view
        }

        public func updateUIView(_ uiView: TextView, context: Context) {
            context.coordinator.onTap = onTap
            context.environment.textFinder?.attach { [weak uiView] in
                uiView?.findInteraction?.presentFindNavigator(showingReplace: false)
            }
            uiView.isEditable = isEditable
            if uiView.contentInset != contentInsets {
                Self.apply(contentInsets, to: uiView)
            }
            // Reapply the document only when the bound text diverges from what the editor itself
            // last reported, i.e. a genuine external change (first load, a reload, a save driven
            // content swap), never our own echoed keystrokes, and never mid scroll. Applying it
            // through `setState` (below) rather than the raw `text` setter is what keeps Runestone's
            // line manager consistent; a bare `uiView.text = text` here would leave it half built and
            // blank the document on the next lazy relayout a scroll triggers.
            guard context.coordinator.lastReportedText != text else { return }
            context.coordinator.applyDocument(text: text, kind: kind, to: uiView)
        }

        public func makeCoordinator() -> Coordinator {
            Coordinator(text: $text)
        }

        /// Sets the insets, keeping a view still at the top resting at the new top.
        private static func apply(_ insets: UIEdgeInsets, to view: UIScrollView) {
            let wasAtTop = view.contentOffset.y <= -view.contentInset.top
            view.contentInset = insets
            view.verticalScrollIndicatorInsets = insets
            if wasAtTop {
                view.contentOffset.y = -insets.top
            }
        }

        private struct StateBox: @unchecked Sendable {
            let state: TextViewState
        }

        @MainActor
        public final class Coordinator: NSObject, TextViewDelegate, UIGestureRecognizerDelegate {
            private let text: Binding<String>
            /// The text the editor last held after an apply or a user edit. `updateUIView` compares
            /// against this to tell an external content change (reapply) from its own echoed edit
            /// (ignore), and `textViewDidChange` refuses to write anything back while we're the ones
            /// mutating the document.
            private(set) var lastReportedText: String
            private var isApplyingDocument = false
            /// Bumped on every apply so a slower off main parse from a superseded apply can't land its
            /// `setState` after a newer one and overwrite the current document.
            private var applyGeneration = 0
            private var hasPlacedFirstLine = false

            var onTap: (() -> Void)?
            weak var view: TextView?

            @objc func tapped() {
                guard view?.isEditable == false else { return }
                onTap?()
            }

            /// Runestone's own taps (selection, links) and the host's still run beside this one.
            public nonisolated func gestureRecognizer(
                _: UIGestureRecognizer,
                shouldRecognizeSimultaneouslyWith _: UIGestureRecognizer
            ) -> Bool {
                true
            }

            init(text: Binding<String>) {
                self.text = text
                lastReportedText = text.wrappedValue
            }

            /// Sets the whole document via `setState`: the only Runestone sanctioned way to load
            /// content and the tree sitter parse together. `TextViewState`'s parse runs off the main
            /// thread so a large file doesn't freeze the UI on open; `StateBox` carries the non
            /// Sendable state back across.
            func applyDocument(text newText: String, kind: String, to view: TextView) {
                lastReportedText = newText
                isApplyingDocument = true
                applyGeneration += 1
                let generation = applyGeneration
                Task {
                    let box = await Task.detached(priority: .userInitiated) {
                        let language = CodeEditorLanguage.language(forKind: kind)
                        let theme = ClearGutterTheme()
                        return StateBox(
                            state: language
                                .map { TextViewState(text: newText, theme: theme, language: $0) }
                                ?? TextViewState(text: newText, theme: theme)
                        )
                    }.value
                    // A newer apply superseded this one while it parsed; drop its stale result and
                    // leave `isApplyingDocument` for the newer apply to clear.
                    guard generation == applyGeneration else { return }
                    view.setState(box.state)
                    isApplyingDocument = false
                    // The first document starts at its first line, below any bar floating over it; a later
                    // reload (after a save) keeps the reader where they were. Runestone lays the new state
                    // out on the next pass and resets the offset, so wait for it.
                    guard !hasPlacedFirstLine else { return }
                    hasPlacedFirstLine = true
                    DispatchQueue.main.async {
                        view.contentOffset.y = -view.contentInset.top
                    }
                }
            }

            /// `textViewDidChange` is a `nonisolated` protocol requirement (Runestone doesn't
            /// annotate it `@MainActor`), so a `@MainActor` method can't satisfy it directly:
            /// but UIKit only ever calls delegate methods on the main thread, so hopping in with
            /// `assumeIsolated` is safe and lets us still touch the main actor isolated `text`.
            public nonisolated func textViewDidChange(_ textView: TextView) {
                MainActor.assumeIsolated {
                    // Ignore the change callbacks Runestone fires while we apply a document (and any
                    // it emits during a scroll relayout): only a real user edit should flow back into
                    // the binding, otherwise a transient value can overwrite the file with empty text.
                    guard !isApplyingDocument else { return }
                    lastReportedText = textView.text
                    text.wrappedValue = textView.text
                }
            }
        }
    }
#endif
