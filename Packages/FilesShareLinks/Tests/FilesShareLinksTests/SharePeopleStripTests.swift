@testable import FilesShareLinks
import Testing

@Suite("People strip")
struct SharePeopleStripTests {
    @Test("The last person in view is cut in half, so the row looks scrollable", arguments: [
        311, 338, 354, 376, 402, 700,
    ])
    func cutsTheLastPerson(width: Double) {
        let step = SharePeopleStripMetrics.step(in: width)
        let shown = (width - SharePeopleStripMetrics.inset) / step
        #expect(abs(shown - shown.rounded(.down) - 0.5) < 0.001)
        #expect(step >= SharePeopleStripMetrics.minimumStep)
    }
}
