@testable import CoreModels
import Foundation
import Testing
import TestUtils

@Suite("FileUndoEntry")
struct FileUndoEntryTests {
    private func item(_ name: String) -> FileItem {
        FileItem(name: name, path: TestFolder.docs, dateModified: MockDate.date, size: 0, kind: TestKind.text)
    }

    private func entry(_ index: Int) -> FileUndoEntry {
        FileUndoEntry(.renamed(item("new\(index).txt"), previousName: "old\(index).txt"))
    }

    @Test("a stack keeps every entry up to the limit and drops only the oldest past it", arguments: [
        (1, 0),
        (Constants.limit, 0),
        (Constants.limit + 1, 1),
    ])
    func keepsTheNewestEntries(recorded: Int, firstKept: Int) {
        var stack: [FileUndoEntry] = []
        for index in 0 ..< recorded {
            stack.record(entry(index))
        }
        #expect(stack.count == recorded - firstKept)
        #expect(stack.first == entry(firstKept))
        #expect(stack.last == entry(recorded - 1))
    }

    @Test("a stack already over the limit is trimmed on the next record")
    func oversizedStackIsTrimmed() {
        var stack = (0 ..< 25).map(entry)
        stack.record(entry(25))
        #expect(stack == (6 ... 25).map(entry))
    }
}

private enum Constants {
    static let limit = 20
}
