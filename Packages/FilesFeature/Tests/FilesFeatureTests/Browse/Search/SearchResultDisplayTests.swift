import CoreModels
import DesignSystem
import FilesClient
@testable import FilesFeature
import FilesSupport
import Localization
import Testing
import TestUtils

struct SearchResultDisplayTests {
    private enum Constants {
        static let kind = "file"
        static let codeLine = "func run() {}"
        static let noExtension = TestFile.makefile
        static let folderKind = "dir"
        static let unknownKind = TestValue.unknown
        static let video = SampleName.clipMP4
        static let serverWords = "You cannot search this folder."
    }

    private func hit(matchLine: String?, matchLineNumber: Int? = nil) -> SearchResultItem {
        SearchResultItem(
            name: SampleName.notesText, path: TestFolder.docs, kind: Constants.kind, matchLine: matchLine,
            matchLineNumber: matchLineNumber
        )
    }

    struct SnippetCase: Sendable {
        let matchLine: String?
        let expected: String?
    }

    nonisolated static let snippetCases = [
        SnippetCase(matchLine: nil, expected: nil),
        SnippetCase(matchLine: "", expected: nil),
        SnippetCase(matchLine: "   \t\n", expected: nil),
        SnippetCase(matchLine: "    \tfunc run() {}  \n", expected: "func run() {}"),
        SnippetCase(matchLine: "inner  spacing kept", expected: "inner  spacing kept"),
    ]

    @Test(arguments: snippetCases)
    func theSnippetIsTheTrimmedMatchedLineOrNilWhenThereIsNothingToShow(_ testCase: SnippetCase) {
        #expect(searchResultSnippet(hit(matchLine: testCase.matchLine)) == testCase.expected)
    }

    @Test("A row says what matched only when it is more than the name, a Mac column always does")
    func theMatchLabelSaysMoreThanTheName() {
        let nameOnly = SearchResultItem(
            name: SampleName.notesText,
            path: TestFolder.docs,
            kind: Constants.kind,
            isNameMatch: true
        )
        let contents = SearchResultItem(
            name: SampleName.notesText, path: TestFolder.docs, kind: Constants.kind,
            matchLine: Constants.codeLine, matchLineNumber: 12, isContentMatch: true
        )
        let both = SearchResultItem(
            name: SampleName.notesText, path: TestFolder.docs, kind: Constants.kind,
            matchLine: Constants.codeLine, matchLineNumber: 3, isNameMatch: true, isContentMatch: true
        )
        let instant = SearchResultItem(name: SampleName.notesText, path: TestFolder.docs, kind: Constants.kind)

        #expect(searchResultRowLabel(nameOnly) == nil)
        #expect(searchResultMatchDescription(nameOnly) == L10n.Browse.searchMatchedByName)
        #expect(searchResultRowLabel(contents) ==
            "\(L10n.Browse.searchMatchedByContent), \(L10n.Browse.searchMatchLineLabel(12))")
        #expect(searchResultRowLabel(both) ==
            "\(L10n.Browse.searchMatchedByBoth), \(L10n.Browse.searchMatchLineLabel(3))")
        #expect(searchResultRowLabel(instant) == nil)
        #expect(searchResultMatchDescription(instant) == nil)
    }

    @Test("A file hit takes its kind from its name, a folder keeps its own")
    func aHitsKindComesFromItsName() {
        let photo = SearchResultItem(name: SampleName.vacationJPG, path: "", kind: Constants.kind)
        #expect(photo.displayKind == TestKind.photo)
        #expect(SearchResultItem(name: Constants.noExtension, path: "", kind: Constants.kind).displayKind == "")
        let folder = SearchResultItem(name: SampleName.photos, path: "", kind: Constants.folderKind)
        #expect(folder.displayKind == Constants.folderKind)
    }

    @Test("A file hit opens like a tapped row, and one without an extension opens as unknown")
    func aFileHitOpensLikeARow() {
        let photo = SearchResultItem(name: SampleName.vacationJPG, path: SampleName.photos, kind: Constants.kind)
            .previewItem(openedAt: MockDate.date)
        let bare = SearchResultItem(name: Constants.noExtension, path: TestFolder.docs, kind: Constants.kind)
            .previewItem(openedAt: MockDate.date)

        #expect(photo == FileItem(
            name: SampleName.vacationJPG,
            path: SampleName.photos,
            dateModified: MockDate.date,
            size: 0,
            kind: TestKind.photo,
            supportsThumbnail: false
        ))
        #expect(bare.kind == Constants.unknownKind)
    }

    @Test("Pictures and videos ask the server for a thumbnail, other files and folders do not")
    func onlyThumbnailableHitsAskForOne() {
        #expect(SearchResultItem(name: SampleName.vacationJPG, path: "", kind: Constants.kind).thumbnailFile?
            .supportsThumbnail == true)
        #expect(SearchResultItem(name: Constants.video, path: "", kind: Constants.kind).thumbnailFile?
            .supportsThumbnail == true)
        #expect(SearchResultItem(name: SampleName.notesText, path: "", kind: Constants.kind).thumbnailFile?
            .supportsThumbnail == false)
        #expect(SearchResultItem(name: SampleName.photos, path: "", kind: Constants.folderKind).thumbnailFile == nil)
    }

    @Test("A hit at the top lives in the root, any other in its folder")
    func theEnclosingFolderIsNamed() {
        #expect(SearchResultItem(name: SampleName.notesText, path: "", kind: Constants.kind)
            .enclosingFolderTitle == L10n
            .Browse.navigationTitle)
        #expect(SearchResultItem(name: SampleName.notesText, path: TestPath.documentsWork, kind: Constants.kind)
            .enclosingFolderTitle == FilesFeatureTestValue.workFolder)
    }

    @Test("A hit in the text names its folder and line, one without a line number its folder and the text")
    func theFindingNamesTheLine() {
        let place = searchResultPlace(hit(matchLine: nil))
        #expect(searchResultFinding(hit(matchLine: Constants.codeLine, matchLineNumber: 12)) ==
            [place, L10n.Browse.searchLineSnippet(12, Constants.codeLine)]
            .joined(separator: InspectorMetrics.separator))
        #expect(searchResultFinding(hit(matchLine: Constants.codeLine)) ==
            [place, Constants.codeLine].joined(separator: InspectorMetrics.separator))
        #expect(searchResultFinding(hit(matchLine: nil)) == nil)
    }

    @Test("A hit says where it lives from the root")
    func aHitSaysWhereItLives() {
        #expect(searchResultLocation(SearchResultItem(
            name: SampleName.notesText,
            path: TestPath.documentsWork,
            kind: Constants.kind
        )) == PersonalSpace.trail(TestPath.documentsWork))
        #expect(searchResultLocation(SearchResultItem(name: SampleName.notesText, path: "", kind: Constants.kind)) ==
            L10n.Browse.navigationTitle)
    }

    struct FailureCase: Sendable {
        let error: FilesClientError
        let message: String
    }

    nonisolated static let failureCases = [
        FailureCase(
            error: .serverMessage(statusCode: 403, message: Constants.serverWords),
            message: Constants.serverWords
        ),
        FailureCase(error: .forbidden(message: Constants.serverWords), message: Constants.serverWords),
        FailureCase(error: .offline, message: L10n.Error.offline),
        FailureCase(error: .sessionExpired, message: L10n.Error.sessionExpired),
        FailureCase(error: .server(statusCode: 500), message: L10n.Browse.searchFailed),
        FailureCase(error: .timedOut, message: L10n.Browse.searchFailed),
    ]

    @Test(
        "A failed search says the server's own words when it has some, as the web client does",
        arguments: failureCases
    )
    func aFailedSearchSaysTheServersWords(_ testCase: FailureCase) {
        #expect(searchFailureMessage(testCase.error) == testCase.message)
    }
}
