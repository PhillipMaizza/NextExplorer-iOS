import CoreModels
import FilesClient
import Foundation
import Testing
import TestUtils

struct SearchTermPropertyTests {
    private enum Constants {
        static let iterations = 4000
        static let maxResults = 12
        static let wildcard = "*"
        static let globCharacters: Set<Character> = ["*", "?"]
    }

    private static func name(using rng: inout SplitMix64, maxLength: Int = 16) -> String {
        FuzzStrings.random(using: &rng, maxLength: maxLength)
            .filter { $0 != "/" }
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func result(using rng: inout SplitMix64) -> SearchResultItem {
        let isContent = rng.next().isMultiple(of: 3)
        return SearchResultItem(
            name: name(using: &rng),
            path: name(using: &rng, maxLength: 6),
            kind: rng.next().isMultiple(of: 2) ? SearchResultItem.fileKind : SearchResultItem.directoryKind,
            matchLine: isContent ? name(using: &rng) : nil,
            isNameMatch: isContent ? nil : true
        )
    }

    private static func results(using rng: inout SplitMix64) -> [SearchResultItem] {
        var seen = Set<String>()
        return (0 ..< Int(rng.next() % UInt64(Constants.maxResults))).map { _ in result(using: &rng) }
            .filter { seen.insert($0.id).inserted }
    }

    @Test("monkey test: ranking keeps every result once, puts names before contents, and settles at once")
    func rankedIsAStablePermutation() {
        var rng = SplitMix64(seed: 0x5EA2_C401)
        for _ in 0 ..< Constants.iterations {
            let term = SearchTerm(Self.name(using: &rng, maxLength: 4))
            let results = Self.results(using: &rng)
            let ranked = term.ranked(results)
            #expect(ranked.map(\.id).sorted() == results.map(\.id).sorted())
            #expect(term.ranked(ranked).map(\.id) == ranked.map(\.id))
            let firstContent = ranked.firstIndex { $0.matchLine != nil } ?? ranked.endIndex
            #expect(ranked[firstContent...].allSatisfy { $0.matchLine != nil })
        }
    }

    @Test("monkey test: merging the words search never repeats a result and keeps every first page result")
    func mergingKeepsEveryResultOnce() {
        var rng = SplitMix64(seed: 0x3E26_1A60)
        for _ in 0 ..< Constants.iterations {
            let term = SearchTerm(Self.name(using: &rng, maxLength: 6))
            let page = SearchPage(items: Self.results(using: &rng), isComplete: rng.next().isMultiple(of: 2))
            let words = SearchPage(items: Self.results(using: &rng), isTruncated: rng.next().isMultiple(of: 2))
            let merged = term.merging(page, with: words)
            let ids = merged.items.map(\.id)
            #expect(ids.count == Set(ids).count)
            #expect(Set(page.items.map(\.id)).isSubset(of: Set(ids)))
            #expect(Set(ids) == Set(page.items.map(\.id) + words.items.map(\.id)))
            #expect(merged.isComplete == (page.isComplete && words.isComplete))
            #expect(merged.isTruncated == (page.isTruncated || words.isTruncated))
        }
    }

    @Test("monkey test: a name matches the same whether its accents come composed or decomposed")
    func matchingIgnoresUnicodeForm() {
        var rng = SplitMix64(seed: 0xACCE_4705)
        for _ in 0 ..< Constants.iterations {
            let term = Self.name(using: &rng, maxLength: 4) + (rng.next().isMultiple(of: 3) ? Constants.wildcard : "")
            let name = Self.name(using: &rng)
            let composed = SearchTerm(term.precomposedStringWithCanonicalMapping)
            let decomposed = SearchTerm(term.decomposedStringWithCanonicalMapping)
            let expected = composed.matches(name.precomposedStringWithCanonicalMapping)
            #expect(composed.matches(name.decomposedStringWithCanonicalMapping) == expected)
            #expect(decomposed.matches(name.precomposedStringWithCanonicalMapping) == expected)
            #expect(composed.rank(name.decomposedStringWithCanonicalMapping) == composed.rank(name))
        }
    }

    @Test("monkey test: a plain term matches every name holding it, and only an equal name ranks first")
    func plainTermMatchesWhereverItIs() {
        var rng = SplitMix64(seed: 0x9A1C_7E53)
        for _ in 0 ..< Constants.iterations {
            let term = SearchTerm(
                Self.name(using: &rng, maxLength: 5)
                    .filter { !Constants.globCharacters.contains($0) }
            )
            guard !term.isEmpty else { continue }
            let text = term.text
            let name = Self.name(using: &rng, maxLength: 4) + text + Self.name(using: &rng, maxLength: 4)
            #expect(term.matches(name))
            #expect(term.rank(text) == 0)
            #expect((term.rank(name) == 0) == (name.lowercased() == text.lowercased()))
        }
    }

    @Test("monkey test: any name as a shape fits itself, whatever regex characters it holds")
    func globFitsItsOwnName() {
        var rng = SplitMix64(seed: 0x610B_F175)
        for _ in 0 ..< Constants.iterations {
            let name = Self.name(using: &rng)
            guard !name.isEmpty else { continue }
            #expect(SearchTerm(name + Constants.wildcard).matches(name))
            #expect(SearchTerm(Constants.wildcard + name).matches(name))
            #expect(SearchTerm("").matches(name))
        }
    }
}
