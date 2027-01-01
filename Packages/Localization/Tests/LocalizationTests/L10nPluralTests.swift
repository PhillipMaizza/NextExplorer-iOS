import Foundation
@testable import Localization
import Testing

/// Every lookup is scoped to its own task with `withLanguage`, so these run in parallel with
/// anything else that reads strings.
@Suite("Plural strings")
struct L10nPluralTests {
    private func en(_ text: () -> String) -> String {
        LocalizationOverride.withLanguage("en", operation: text)
    }

    private func failureOther(_ language: String, _ count: Int) -> String {
        LocalizationOverride.withLanguage(language) { L10n.ShareUpload.failureOther(count) }
    }

    private struct PluralCase: Sendable, CustomTestStringConvertible {
        let language: String
        let rule: String
        let count: Int
        let text: String

        var testDescription: String {
            "\(language) \(count), \(rule)"
        }
    }

    private static let pluralCases = [
        PluralCase(language: "ru", rule: "four forms", count: 1, text: "1 файл не удалось загрузить."),
        PluralCase(language: "ru", rule: "four forms", count: 3, text: "3 файла не удалось загрузить."),
        PluralCase(language: "ru", rule: "four forms", count: 5, text: "5 файлов не удалось загрузить."),
        PluralCase(language: "ru", rule: "four forms", count: 21, text: "21 файл не удалось загрузить."),
        PluralCase(language: "ru", rule: "four forms", count: 11, text: "11 файлов не удалось загрузить."),
        PluralCase(language: "ar", rule: "six forms, each with its own exact text", count: 0, text: "تعذّر رفع 0 ملف."),
        PluralCase(language: "ar", rule: "six forms, each with its own exact text", count: 1, text: "تعذّر رفع 1 ملف."),
        PluralCase(
            language: "ar",
            rule: "six forms, each with its own exact text",
            count: 2,
            text: "تعذّر رفع 2 ملفين."
        ),
        PluralCase(
            language: "ar",
            rule: "six forms, each with its own exact text",
            count: 3,
            text: "تعذّر رفع 3 ملفات."
        ),
        PluralCase(
            language: "ar",
            rule: "six forms, each with its own exact text",
            count: 11,
            text: "تعذّر رفع 11 ملفًا."
        ),
        PluralCase(
            language: "ar",
            rule: "six forms, each with its own exact text",
            count: 100,
            text: "تعذّر رفع 100 ملف."
        ),
        PluralCase(language: "ja", rule: "one form for every count", count: 0, text: "0 個のファイルをアップロードできませんでした。"),
        PluralCase(language: "ja", rule: "one form for every count", count: 1, text: "1 個のファイルをアップロードできませんでした。"),
        PluralCase(language: "ja", rule: "one form for every count", count: 2, text: "2 個のファイルをアップロードできませんでした。"),
        PluralCase(language: "ja", rule: "one form for every count", count: 7, text: "7 個のファイルをアップロードできませんでした。"),
        PluralCase(language: "ja", rule: "one form for every count", count: 100, text: "100 個のファイルをアップロードできませんでした。"),
        PluralCase(
            language: "pl",
            rule: "one, few and many; 12 to 14 are many, not few",
            count: 1,
            text: "1 plik nie mógł zostać przesłany."
        ),
        PluralCase(
            language: "pl",
            rule: "one, few and many; 12 to 14 are many, not few",
            count: 2,
            text: "2 pliki nie mogły zostać przesłane."
        ),
        PluralCase(
            language: "pl",
            rule: "one, few and many; 12 to 14 are many, not few",
            count: 5,
            text: "5 plików nie mogło zostać przesłanych."
        ),
        PluralCase(
            language: "pl",
            rule: "one, few and many; 12 to 14 are many, not few",
            count: 22,
            text: "22 pliki nie mogły zostać przesłane."
        ),
        PluralCase(
            language: "pl",
            rule: "one, few and many; 12 to 14 are many, not few",
            count: 12,
            text: "12 plików nie mogło zostać przesłanych."
        ),
        PluralCase(
            language: "pl",
            rule: "one, few and many; 12 to 14 are many, not few",
            count: 0,
            text: "0 plików nie mogło zostać przesłanych."
        ),
        PluralCase(
            language: "ro",
            rule: "one, few (0 and 2 to 19) and other (20 and up)",
            count: 1,
            text: "1 fișier nu a putut fi încărcat."
        ),
        PluralCase(
            language: "ro",
            rule: "one, few (0 and 2 to 19) and other (20 and up)",
            count: 0,
            text: "0 fișiere nu au putut fi încărcate."
        ),
        PluralCase(
            language: "ro",
            rule: "one, few (0 and 2 to 19) and other (20 and up)",
            count: 2,
            text: "2 fișiere nu au putut fi încărcate."
        ),
        PluralCase(
            language: "ro",
            rule: "one, few (0 and 2 to 19) and other (20 and up)",
            count: 19,
            text: "19 fișiere nu au putut fi încărcate."
        ),
        PluralCase(
            language: "ro",
            rule: "one, few (0 and 2 to 19) and other (20 and up)",
            count: 20,
            text: "20 de fișiere nu au putut fi încărcate."
        ),
        PluralCase(
            language: "hi",
            rule: "0 and 1 are one, everything else is other",
            count: 0,
            text: "0 फ़ाइल अपलोड नहीं की जा सकी।"
        ),
        PluralCase(
            language: "hi",
            rule: "0 and 1 are one, everything else is other",
            count: 1,
            text: "1 फ़ाइल अपलोड नहीं की जा सकी।"
        ),
        PluralCase(
            language: "hi",
            rule: "0 and 1 are one, everything else is other",
            count: 2,
            text: "2 फ़ाइलें अपलोड नहीं की जा सकीं।"
        ),
    ]

    @Test("Every language picks its own plural form", arguments: pluralCases)
    private func pluralForm(_ testCase: PluralCase) {
        #expect(failureOther(testCase.language, testCase.count) == testCase.text)
    }

    @Test("A move with skips picks its form from the moved count, not the skipped one")
    func pluralFollowsTheMovedCount() {
        #expect(en { L10n.Browse.transferMovedWithSkipped(1, 5) } == "Moved 1 item, skipped 5")
        #expect(en { L10n.Browse.transferMovedWithSkipped(5, 1) } == "Moved 5 items, skipped 1")
        #expect(en { L10n.Browse.transferCopiedWithSkipped(1, 2) } == "Copied 1 item, skipped 2")
        #expect(en { L10n.Browse.transferCopiedWithSkipped(3, 1) } == "Copied 3 items, skipped 1")
    }

    @Test("A scoped language does not leak into other work on the same process")
    func scopeStaysLocal() {
        let before = L10n.Common.cancel
        let scoped = LocalizationOverride.withLanguage("de") { L10n.Common.cancel }
        #expect(scoped == "Abbrechen")
        #expect(L10n.Common.cancel == before)
    }
}
