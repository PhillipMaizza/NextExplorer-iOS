#if os(macOS)
    import Foundation
    import NXTFoundation

    public enum PrettyText {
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

        private static let indentWidth = 2
        private static let crampedLineGrowth = 2

        public static func format(_ text: String, kind: String) -> String? {
            guard let format = Format(kind: kind) else { return nil }
            let formatted = switch format {
            case .json: json(text)
            case .xml: xml(text)
            }
            guard let formatted, lineCount(formatted) > lineCount(text) * crampedLineGrowth else { return nil }
            return formatted
        }

        private static func lineCount(_ text: String) -> Int {
            text.trimmed.split(separator: "\n").count
        }

        private static func json(_ text: String) -> String? {
            guard let data = text.data(using: .utf8),
                  (try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)) != nil
            else { return nil }
            var printer = JSONPrinter()
            Array(data).forEach { printer.consume($0) }
            return String(decoding: printer.output, as: UTF8.self)
        }

        private struct JSONPrinter {
            private enum Mode {
                case structural
                case opened
                case inString
                case escaped
            }

            var output: [UInt8] = []
            private var depth = 0
            private var mode = Mode.structural

            private mutating func newline() {
                output.append(UInt8(ascii: "\n"))
                output.append(contentsOf: repeatElement(UInt8(ascii: " "), count: depth * PrettyText.indentWidth))
            }

            mutating func consume(_ byte: UInt8) {
                switch mode {
                case .structural, .opened: consumeStructural(byte)
                case .inString, .escaped: consumeInString(byte)
                }
            }

            private mutating func consumeInString(_ byte: UInt8) {
                output.append(byte)
                if mode == .escaped {
                    mode = .inString
                } else if byte == UInt8(ascii: "\\") {
                    mode = .escaped
                } else if byte == UInt8(ascii: "\"") {
                    mode = .structural
                }
            }

            private mutating func consumeStructural(_ byte: UInt8) {
                guard byte > UInt8(ascii: " ") else { return }
                let isCloser = byte == UInt8(ascii: "}") || byte == UInt8(ascii: "]")
                if isCloser {
                    depth -= 1
                }
                if isCloser != (mode == .opened) {
                    newline()
                }
                mode = .structural
                output.append(byte)
                switch byte {
                case UInt8(ascii: "\""):
                    mode = .inString
                case UInt8(ascii: "{"), UInt8(ascii: "["):
                    mode = .opened
                    depth += 1
                case UInt8(ascii: ","):
                    newline()
                case UInt8(ascii: ":"):
                    output.append(UInt8(ascii: " "))
                default:
                    break
                }
            }
        }

        private static func xml(_ text: String) -> String? {
            guard let document = try? XMLDocument(xmlString: text, options: []),
                  let root = document.rootElement() else { return nil }
            let body = root.xmlString(options: [.nodePrettyPrint])
            let source = text.trimmed
            guard source.hasPrefix("<?xml"), let end = source.range(of: "?>") else { return body }
            return source[..<end.upperBound] + "\n" + body
        }
    }
#endif
