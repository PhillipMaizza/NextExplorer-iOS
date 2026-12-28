import DesignSystem
import Foundation
import Localization

public struct ErrorMessageParts: Equatable {
    public let title: String
    public let advice: String?

    private static var messagesWithAdvice: [String] {
        [
            L10n.Error.offline,
            L10n.Error.timedOut,
            L10n.Settings.accountChangeFailed,
            L10n.Settings.signOutFailed,
            L10n.Settings.switchFailed,
        ]
    }

    public init(_ message: String) {
        let lines = message.split(separator: "\n", maxSplits: 1).map(String.init)
        if lines.count > 1 {
            title = lines[0]
            advice = lines[1]
            return
        }
        guard Self.messagesWithAdvice.contains(message),
              let sentence = message.rangeOfFirstSentence, sentence.upperBound < message.endIndex
        else {
            title = message
            advice = nil
            return
        }
        title = message[sentence].trimmingCharacters(in: .whitespaces)
        advice = message[sentence.upperBound...].trimmingCharacters(in: .whitespaces)
    }
}

private extension String {
    var rangeOfFirstSentence: Range<String.Index>? {
        var range: Range<String.Index>?
        enumerateSubstrings(in: startIndex..., options: [.bySentences, .substringNotRequired]) { _, _, sentence, stop in
            range = sentence
            stop = true
        }
        return range
    }
}

public extension DSToastMessage {
    static func failure(
        message: String,
        actionTitle: String? = nil,
        id: String = UUID().uuidString,
        action: (() -> Void)? = nil
    ) -> DSToastMessage {
        let parts = ErrorMessageParts(message)
        return .failure(parts.title, detail: parts.advice, actionTitle: actionTitle, id: id, action: action)
    }

    static func briefFailure(message: String, id: String = UUID().uuidString) -> DSToastMessage {
        let parts = ErrorMessageParts(message)
        return .briefFailure(parts.title, detail: parts.advice, id: id)
    }
}
