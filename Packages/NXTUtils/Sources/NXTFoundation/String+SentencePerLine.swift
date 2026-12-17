import Foundation

public extension String {
    var sentencePerLine: String {
        var sentences: [String] = []
        enumerateSubstrings(in: startIndex..., options: .bySentences) { sentence, _, _, _ in
            if let sentence { sentences.append(sentence.trimmed) }
        }
        return sentences.joined(separator: "\n")
    }
}
