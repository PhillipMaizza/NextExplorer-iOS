#if os(macOS)
    import Foundation

    enum PrettyText {
        private enum Format {
            case json
            case xml

            init?(kind: String) {
                switch kind.lowercased() {
                case "json": self = .json
                case "xml", "plist": self = .xml
                default: return nil
                }
            }
        }

        private static let indent = "  "
        private static let crampedLineGrowth = 2

        static func format(_ text: String, kind: String) -> String? {
            guard let format = Format(kind: kind) else { return nil }
            let formatted = switch format {
            case .json: json(text)
            case .xml: xml(text)
            }
            guard let formatted, lineCount(formatted) > lineCount(text) * crampedLineGrowth else { return nil }
            return formatted
        }

        private static func lineCount(_ text: String) -> Int {
            text.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: "\n").count
        }

        private static func json(_ text: String) -> String? {
            guard let data = text.data(using: .utf8),
                  (try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)) != nil
            else { return nil }
            var printer = JSONPrinter()
            text.forEach { printer.consume($0) }
            return printer.output
        }

        private struct JSONPrinter {
            private enum Mode {
                case structural
                case inString
                case escaped
            }

            var output = ""
            private var depth = 0
            private var mode = Mode.structural
            private var pendingOpen: Character?

            private mutating func newline() {
                output += "\n" + String(repeating: PrettyText.indent, count: depth)
            }

            mutating func consume(_ character: Character) {
                if mode == .structural, character.isWhitespace {
                    return
                }
                if let open = pendingOpen {
                    pendingOpen = nil
                    if (character == "}" && open == "{") || (character == "]" && open == "[") {
                        output.append(character)
                        depth -= 1
                        return
                    }
                    newline()
                }
                switch mode {
                case .structural: consumeStructural(character)
                case .inString, .escaped: consumeInString(character)
                }
            }

            private mutating func consumeInString(_ character: Character) {
                output.append(character)
                if mode == .escaped {
                    mode = .inString
                } else if character == "\\" {
                    mode = .escaped
                } else if character == "\"" {
                    mode = .structural
                }
            }

            private mutating func consumeStructural(_ character: Character) {
                switch character {
                case "\"":
                    mode = .inString
                    output.append(character)
                case "{", "[":
                    output.append(character)
                    depth += 1
                    pendingOpen = character
                case "}", "]":
                    depth -= 1
                    newline()
                    output.append(character)
                case ",":
                    output.append(character)
                    newline()
                case ":":
                    output += ": "
                default:
                    output.append(character)
                }
            }
        }

        private static func xml(_ text: String) -> String? {
            guard let document = try? XMLDocument(xmlString: text, options: []),
                  let root = document.rootElement() else { return nil }
            let body = root.xmlString(options: [.nodePrettyPrint])
            let source = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard source.hasPrefix("<?xml"), let end = source.range(of: "?>") else { return body }
            return source[..<end.upperBound] + "\n" + body
        }
    }
#endif
