@testable import DesignSystem
import Testing

struct FormSheetPhaseTests {
    struct Case: Sendable {
        let phase: FormSheetPhase
        let isWorking: Bool
        let isSuccess: Bool
    }

    @Test(
        "A phase is working, succeeded or neither, never both",
        arguments: [
            Case(phase: .editing, isWorking: false, isSuccess: false),
            Case(phase: .working, isWorking: true, isSuccess: false),
            Case(phase: .succeeded, isWorking: false, isSuccess: true),
        ]
    )
    func flags(_ testCase: Case) {
        #expect(testCase.phase.isWorking == testCase.isWorking)
        #expect(testCase.phase.isSuccess == testCase.isSuccess)
    }

    @Test("A working flag maps to working or editing", arguments: [true, false])
    func initFromFlag(_ isWorking: Bool) {
        #expect(FormSheetPhase(isWorking: isWorking) == (isWorking ? .working : .editing))
    }

    @Test("The cases above cover every phase")
    func coversEveryCase() {
        #expect(FormSheetPhase.allCases.count == 3)
    }
}
