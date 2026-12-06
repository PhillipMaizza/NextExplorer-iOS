import ComposableArchitecture
import CoreModels
@testable import FolderPickerFeature
import Foundation
import TestUtils

/// Fixtures shared by the picker suites.
@MainActor
protocol DestinationPickerTestHelpers {}

extension DestinationPickerTestHelpers {
    var serverURL: URL {
        URL(string: TestHost.exampleURLString)!
    }

    nonisolated func folder(_ name: String, path: String = "") -> FileItem {
        FileItem(name: name, path: path, dateModified: MockDate.date, size: 0, kind: FileItem.directoryKind)
    }

    nonisolated func file(_ name: String, path: String = "") -> FileItem {
        FileItem(name: name, path: path, dateModified: MockDate.date, size: 0, kind: TestKind.text)
    }

    nonisolated var shortSearchTerm: String {
        "p"
    }

    nonisolated func access() -> FileAccess {
        FileAccess(canRead: true, canWrite: true, canUpload: true, canDelete: true, canShare: false, canDownload: true)
    }

    func finishLoad(_ state: inout DestinationPickerFeature.State, folders: [FileItem]) {
        state.phase = .loaded
        state.currentAccess = access()
        state.folders = IdentifiedArray(uniqueElements: folders)
    }

    func startLoading(_ state: inout DestinationPickerFeature.State, at path: String, history: [String]) {
        state.directoryPath = path
        state.navigationHistory = history
        state.phase = .loading
        state.currentAccess = nil
    }

    func finishLoadChild(_ state: inout DestinationPickerFeature.State, of path: String) {
        finishLoad(&state, folders: [folder(PickerConstants.childFolder, path: path)])
    }

    nonisolated func summerFolderResult(path: String) -> SearchResultItem {
        SearchResultItem(name: PickerConstants.summerFolder, path: path, kind: SearchResultItem.directoryKind)
    }
}

enum PickerConstants {
    static let searchTerm = "sum"
    static let longerSearchTerm = "summ"
    static let searchTermWithSpace = "sum "
    static let summerFolder = "Summer"
    static let workFolder = "Work"
    static let childFolder = "Child"
    static let documentsReports = "Documents/Reports"
}
