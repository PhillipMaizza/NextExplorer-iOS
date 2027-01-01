import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

/// What select mode and the `+` menu offer on a screen.
@Suite(.isolatedDependencies)
@MainActor
struct BrowseSelectionGateTests {
    private let photo = BrowseFixtures.file(TestFile.aPhoto, in: TestPath.docsLowercase, size: 1)
    private let notes = BrowseFixtures.file(SampleName.notesText, in: TestPath.docsLowercase, size: 1)

    @Test("A saved copy shown with no network offers select mode only when something in it is kept")
    func selectModeNeedsAKeptItemOffline() {
        var state = BrowseFixtures.loadedState(TestPath.docsLowercase, items: [photo, notes])
        #expect(state.canSelectItems)
        state.dataSource = .cached(fetchedAt: MockDate.date)
        #expect(!state.canSelectItems)
        state.offline.offlineItemIDs = [photo.id]
        #expect(state.canSelectItems)
    }

    @Test("The selection menu is off when nothing in it applies to the picked items")
    func theMenuNeedsAnAction() {
        #expect(!SelectionActionsMenu.Availability(single: photo, canGetInfo: false).hasActions)
        #expect(SelectionActionsMenu.Availability(single: photo).hasActions)
        #expect(!SelectionActionsMenu.Availability(canGetInfo: true).hasActions)
        #expect(SelectionActionsMenu.Availability(canGetInfo: false, canKeepOffline: true).hasActions)
    }

    @Test("A kept screen offers nothing to add even before its access lands, a live one does")
    func addingWaitsForAccessOnlyOnLiveScreens() {
        var state = BrowseFixtures.state(TestPath.docsLowercase)
        #expect(state.canAddHere)
        state.isKeptOffline = true
        #expect(!state.canAddHere)
        #expect(!state.canUploadHere)
    }

    @Test("A folder that failed to load offers nothing to add, since its access never landed")
    func aFailedFolderOffersNothingToAdd() {
        var state = BrowseFixtures.state(TestPath.docsLowercase)
        state.phase = .failed(TestValue.gone)
        #expect(!state.canAddHere)
        #expect(!state.canUploadHere)
    }

    @Test("The root holds no files of its own, so it offers no upload even when access allows one")
    func theRootOffersNoUpload() {
        var state = BrowseFixtures.state(TestPath.root)
        state.access = BrowseTestSupport.fullAccess
        #expect(!state.canUploadHere)
        #expect(!state.canAddHere)
    }
}
