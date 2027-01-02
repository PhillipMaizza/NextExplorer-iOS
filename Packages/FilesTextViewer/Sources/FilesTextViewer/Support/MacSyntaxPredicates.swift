#if os(macOS)
    import Foundation
    import TreeSitter

    struct MacSyntaxPredicates {
        private enum Argument {
            case capture(UInt32)
            case string(String)
        }

        private struct Predicate {
            let name: String
            let arguments: [Argument]
        }

        private let query: OpaquePointer
        private let text: [UInt16]
        private var patterns: [UInt16: [Predicate]] = [:]
        private var expressions: [String: NSRegularExpression?] = [:]

        init(query: OpaquePointer, text: [UInt16]) {
            self.query = query
            self.text = text
        }

        mutating func accept(_ match: TSQueryMatch) -> Bool {
            let predicates = patterns[match.pattern_index] ?? read(match.pattern_index)
            patterns[match.pattern_index] = predicates
            return predicates.allSatisfy { holds($0, in: match) }
        }

        private func read(_ pattern: UInt16) -> [Predicate] {
            var count: UInt32 = 0
            guard let steps = ts_query_predicates_for_pattern(query, UInt32(pattern), &count) else { return [] }
            return UnsafeBufferPointer(start: steps, count: Int(count))
                .split { $0.type == TSQueryPredicateStepTypeDone }
                .compactMap { steps in
                    guard let first = steps.first, first.type == TSQueryPredicateStepTypeString else { return nil }
                    return Predicate(name: string(first.value_id), arguments: steps.dropFirst().map { step in
                        step.type == TSQueryPredicateStepTypeCapture
                            ? .capture(step.value_id)
                            : .string(string(step.value_id))
                    })
                }
        }

        private func string(_ id: UInt32) -> String {
            var length: UInt32 = 0
            guard let pointer = ts_query_string_value_for_id(query, id, &length) else { return "" }
            return String(decoding: UnsafeRawBufferPointer(start: pointer, count: Int(length)), as: UTF8.self)
        }

        private mutating func holds(_ predicate: Predicate, in match: TSQueryMatch) -> Bool {
            guard case let .capture(id)? = predicate.arguments.first else { return true }
            let words = captured(id, in: match)
            let others = predicate.arguments.dropFirst().flatMap { argument in
                switch argument {
                case let .capture(id): captured(id, in: match)
                case let .string(value): [value]
                }
            }
            switch predicate.name {
            case "eq?", "any-of?":
                return words.allSatisfy(others.contains)
            case "not-eq?", "not-any-of?":
                return !words.contains(where: others.contains)
            case "match?":
                return words.allSatisfy { matches($0, others.first) }
            case "not-match?":
                return !words.contains { matches($0, others.first) }
            default:
                return true
            }
        }

        private func captured(_ id: UInt32, in match: TSQueryMatch) -> [String] {
            UnsafeBufferPointer(start: match.captures, count: Int(match.capture_count))
                .filter { $0.index == id }
                .map { capture in
                    let start = Int(ts_node_start_byte(capture.node)) / 2
                    let end = Int(ts_node_end_byte(capture.node)) / 2
                    return String(decoding: text[start ..< max(start, end)], as: UTF16.self)
                }
        }

        private mutating func matches(_ word: String, _ pattern: String?) -> Bool {
            guard let pattern else { return true }
            let expression = expressions[pattern] ?? (try? NSRegularExpression(pattern: pattern))
            expressions[pattern] = expression
            guard let expression else { return true }
            return expression.firstMatch(in: word, range: NSRange(location: 0, length: word.utf16.count)) != nil
        }
    }
#endif
