import ComposableArchitecture
import CoreModels
@testable import FolderPickerFeature
import Foundation
import Localization
import Testing
import TestUtils

@MainActor
struct DestinationPickerListDisplayTests: DestinationPickerTestHelpers {
    private func state() -> DestinationPickerFeature.State {
        DestinationPickerFeature.State(serverURL: serverURL, items: [file(TestFile.aText)])
    }

    @Test("The list display follows the load phase and the folders")
    func browseDisplay() {
        var state = state()
        state.phase = .loading
        #expect(state.listDisplay == .loading)
        state.phase = .failed(L10n.Browse.destinationPickerLoadFailed)
        #expect(state.listDisplay == .failed(L10n.Browse.destinationPickerLoadFailed))
        finishLoad(&state, folders: [])
        #expect(state.listDisplay == .noFolders)
        finishLoad(&state, folders: [folder(SampleName.photos)])
        #expect(state.listDisplay == .folders)
    }

    @Test("A searchable term switches the list to the search phase")
    func searchDisplay() {
        var state = state()
        state.searchQuery = PickerConstants.searchTerm
        state.searchPhase = .loading
        #expect(state.listDisplay == .searching)
        state.searchPhase = .failed(L10n.Browse.destinationPickerLoadFailed)
        #expect(state.listDisplay == .searchFailed(L10n.Browse.destinationPickerLoadFailed))
        state.searchPhase = .loaded
        #expect(state.listDisplay == .noSearchResults)
        state.searchResults = [summerFolderResult(path: "")]
        #expect(state.listDisplay == .searchResults)
    }

    @Test("Items show in the header wherever the picker is about files")
    func showsItems() {
        var state = state()
        #expect(state.showsItems)
        #expect(state.headerItemCount == 1)
        state.purpose = .restore
        #expect(state.headerItemCount == 1)
        state.purpose = .launchFolder
        #expect(!state.showsItems)
        #expect(state.headerItemCount == 0)
    }

    @Test("The status line prefers the short term hint, then the refusal, then the destination")
    func statusMessage() {
        var state = state()
        #expect(state.statusMessage == nil)
        finishLoad(&state, folders: [folder(SampleName.photos)])
        #expect(state.statusMessage != nil)
        state.searchQuery = shortSearchTerm
        #expect(state.statusMessage == SearchHint.tooShort)
    }

    @Test("The iPhone says why a folder refuses the items, not that a folder is still to be chosen", arguments: [
        ("", nil),
        (SampleName.photos, L10n.Browse.destinationPickerIntoItself),
    ] as [(String, String?)])
    func phoneRefusal(folder: String, message: String?) {
        var state = DestinationPickerFeature.State(serverURL: serverURL, items: [self.folder(SampleName.photos)])
        state.directoryPath = folder
        finishLoad(&state, folders: [])
        #expect(state.phoneRefusalMessage == message)
    }

    @Test("The root notice shows for an upload at the root without a search")
    func rootNotice() {
        var state = DestinationPickerFeature.State(serverURL: serverURL, uploadStartingAt: "")
        #expect(state.showsRootNotice)
        state.searchQuery = PickerConstants.searchTerm
        #expect(!state.showsRootNotice)
    }
}
