#if os(macOS)
    @testable import FilesTextViewer
    import Testing

    struct MacLineNumberRulerTests {
        private enum Constants {
            static let text = "ab\n\ncd\n"
        }

        @Test("Each line starts after a newline")
        func linesStartAfterNewlines() {
            #expect(MacLineNumberRuler.lineStarts(in: Constants.text) == [0, 3, 4, 7])
        }

        @Test("An offset maps to the line that holds it", arguments: [
            (0, 1), (2, 1), (3, 2), (5, 3), (7, 4),
        ])
        func offsetsMapToTheirLine(offset: Int, line: Int) {
            let starts = MacLineNumberRuler.lineStarts(in: Constants.text)

            #expect(MacLineNumberRuler.lineNumber(atOffset: offset, lineStarts: starts) == line)
        }

        @Test("Text with no newline is one line")
        func textWithoutNewlinesIsOneLine() {
            let starts = MacLineNumberRuler.lineStarts(in: "")

            #expect(starts == [0])
            #expect(MacLineNumberRuler.lineNumber(atOffset: 0, lineStarts: starts) == 1)
        }
    }
#endif
