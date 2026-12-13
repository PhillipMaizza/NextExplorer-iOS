import ComposableArchitecture
import CoreModels
import FilesSupport
import Foundation

extension BrowseSearchFeature {
    func renameHit(_ state: inout State, from originalID: String, to renamed: FileItem) {
        let rename: (SearchResultItem) -> SearchResultItem = { hit in
            guard hit.id == originalID else { return hit }
            return SearchResultItem(
                name: renamed.name,
                path: hit.path,
                kind: hit.kind,
                matchLine: hit.matchLine,
                matchLineNumber: hit.matchLineNumber,
                isNameMatch: hit.isNameMatch,
                isContentMatch: hit.isContentMatch
            )
        }
        if let results = state.searchResults {
            state.searchResults = IdentifiedArrayOf.firstWins(results.map(rename))
        }
        state.elsewhereResults = state.elsewhereResults.map(rename)
        if state.searchOnDeviceIDs.remove(originalID) != nil {
            state.searchOnDeviceIDs.insert(renamed.id)
        }
    }
}
