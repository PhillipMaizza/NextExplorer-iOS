import Foundation

struct ToastSentences: Equatable {
    private static let fullStops: Set<Character> = [".", "。", "।"]

    let title: String
    let detail: String?

    init(_ text: String) {
        guard let last = text.last, Self.fullStops.contains(last), !text.hasSuffix("..") else {
            title = text
            detail = nil
            return
        }
        var sentences: [String] = []
        text.enumerateSubstrings(in: text.startIndex..., options: .bySentences) { sentence, _, _, _ in
            if let sentence = sentence?.trimmingCharacters(in: .whitespacesAndNewlines), !sentence.isEmpty {
                sentences.append(sentence)
            }
        }
        guard let first = sentences.first, let stop = first.last, Self.fullStops.contains(stop) else {
            title = text
            detail = nil
            return
        }
        title = String(first.dropLast())
        detail = sentences.count > 1 ? sentences.dropFirst().joined(separator: " ") : nil
    }
}
