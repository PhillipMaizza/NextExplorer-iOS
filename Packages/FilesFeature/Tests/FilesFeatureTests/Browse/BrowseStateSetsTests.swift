import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import Testing
import TestUtils

@MainActor
struct BrowseStateSetsTests {
    typealias State = BrowseFeature.State
    typealias Flag = Sendable & WritableKeyPath<State, Bool>

    struct MemberCase<Members: OptionSet & Sendable>: Sendable {
        let flag: Flag
        let member: Members
    }

    private enum Constants {
        static let allCapabilities: State.ServerCapabilities = [.personalSpace, .trash, .userVolumes, .versions]
        static let allFacts: State.ListingFacts = [.favoritesLoaded, .cachePaint, .keptOffline]
        static let allWork: State.InFlightWork = [.fileAction, .bulkAction]
        static let allTraits: State.PreviewTraits = [.outsideListing, .editing]
    }

    private func roundTrip<Members: OptionSet & Sendable>(
        _ testCase: MemberCase<Members>,
        all: Members,
        in set: WritableKeyPath<State, Members>
    ) where Members.Element == Members {
        var state = BrowseFixtures.state()
        let others = all.subtracting(testCase.member)
        state[keyPath: set] = others
        #expect(!state[keyPath: testCase.flag])

        state[keyPath: testCase.flag] = true
        #expect(state[keyPath: testCase.flag])
        #expect(state[keyPath: set] == all)

        state[keyPath: testCase.flag] = false
        #expect(state[keyPath: set] == others)
    }

    @Test("Each server capability flag sets and clears only its own member", arguments: [
        MemberCase(flag: \State.isPersonalSpaceEnabled, member: State.ServerCapabilities.personalSpace),
        MemberCase(flag: \State.isTrashAvailable, member: .trash),
        MemberCase(flag: \State.isUserVolumesEnabled, member: .userVolumes),
        MemberCase(flag: \State.isVersionsEnabled, member: .versions),
    ])
    func serverCapabilities(_ testCase: MemberCase<State.ServerCapabilities>) {
        roundTrip(testCase, all: Constants.allCapabilities, in: \.serverFeatures)
    }

    @Test("Each listing fact sets and clears only its own member", arguments: [
        MemberCase(flag: \State.hasLoadedFavorites, member: State.ListingFacts.favoritesLoaded),
        MemberCase(flag: \State.isShowingCachePaint, member: .cachePaint),
        MemberCase(flag: \State.isKeptOffline, member: .keptOffline),
    ])
    func listingFacts(_ testCase: MemberCase<State.ListingFacts>) {
        roundTrip(testCase, all: Constants.allFacts, in: \.listingFacts)
    }

    @Test("A single file action and a bulk action run side by side without clearing each other", arguments: [
        MemberCase(flag: \State.isPerformingFileAction, member: State.InFlightWork.fileAction),
        MemberCase(flag: \State.isBulkActionInFlight, member: .bulkAction),
    ])
    func inFlightWork(_ testCase: MemberCase<State.InFlightWork>) {
        roundTrip(testCase, all: Constants.allWork, in: \.inFlight)
    }

    @Test("Each preview trait sets and clears only its own member", arguments: [
        MemberCase(flag: \State.isPreviewOutsideListing, member: State.PreviewTraits.outsideListing),
        MemberCase(flag: \State.isPreviewEditing, member: .editing),
    ])
    func previewTraits(_ testCase: MemberCase<State.PreviewTraits>) {
        roundTrip(testCase, all: Constants.allTraits, in: \.previewTraits)
    }

    struct NameSheetCase: Sendable {
        let current: State.NameSheet?
        let sheet: State.NameSheet
        let value: Bool
        let expected: State.NameSheet?
    }

    @Test("Each name sheet flag drives its own sheet and leaves the other one's", arguments: [
        NameSheetCase(current: .newFile, sheet: .newFolder, value: true, expected: .newFolder),
        NameSheetCase(current: .newFile, sheet: .newFolder, value: false, expected: .newFile),
        NameSheetCase(current: .newFolder, sheet: .newFile, value: true, expected: .newFile),
        NameSheetCase(current: .newFolder, sheet: .newFile, value: false, expected: .newFolder),
    ])
    func nameSheet(_ testCase: NameSheetCase) {
        var state = BrowseFixtures.state()
        state.newItem.nameSheet = testCase.current

        state.newItem.nameSheet[presenting: testCase.sheet] = testCase.value

        #expect(state.newItem.nameSheet == testCase.expected)
        #expect(state.isNewFolderSheetPresented == (testCase.expected == .newFolder))
        #expect(state.isNewFileSheetPresented == (testCase.expected == .newFile))
    }

    @Test("A bulk delete that starts during a create hands back only its own work when both end")
    func childWorkDuringACreateLeavesNoLock() {
        var state = BrowseFixtures.state()
        state.newItem.isCreating = true
        state.deleteContext.inFlight.insert(.bulkAction)
        state.newItem.isCreating = false
        state.deleteContext.inFlight.remove(.bulkAction)

        #expect(state.inFlight == [])
    }
}
