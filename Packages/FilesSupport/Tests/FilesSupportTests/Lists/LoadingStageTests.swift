@testable import FilesSupport
import Testing

struct LoadingStageTests {
    @Test(arguments: [true, false])
    func theWaitKeepsTheSearchFieldAsItWas(wasShown: Bool) {
        #expect(LoadingStage.waiting(showsSearch: wasShown).showsSearch(!wasShown, isLoading: true) == wasShown)
    }

    @Test(arguments: [LoadingStage.initial, .due], [true, false])
    func aSettledListDecidesAboutTheSearchField(stage: LoadingStage, isShown: Bool) {
        #expect(stage.showsSearch(isShown, isLoading: false) == isShown)
    }

    @Test(arguments: [true, false])
    func aSlowLoadShowsTheSearchFieldTheListAsksFor(isShown: Bool) {
        #expect(LoadingStage.due.showsSearch(isShown, isLoading: true) == isShown)
    }
}
