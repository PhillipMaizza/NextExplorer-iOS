@testable import CoreModels
import Foundation
import Testing

@Suite("BrowseResult decoding")
struct BrowseResultDecodingTests {
    @Test("decodes items alongside the access object")
    func decodesItemsAndAccess() throws {
        let result = try CoreModelsFixture.browseResultDirectoryWithAccess.decode(BrowseResult.self)
        #expect(result.items.count == 1)
        #expect(result.access.canRead == true)
        #expect(result.access.canWrite == false)
        #expect(result.path == "Home")
    }

    @Test("a listing inside a received share names the shared folder, falling back to the label")
    func decodesShareInfo() throws {
        let result = try CoreModelsFixture.browseResultReceivedShare.decode(BrowseResult.self)
        #expect(result.shareInfo?.name == "OnlyImg")
        #expect(BrowseResult.ShareInfo(label: "TO-DEMOUSER", sourceFolderName: "").name == "TO-DEMOUSER")
        #expect(BrowseResult.ShareInfo(label: nil, sourceFolderName: "").name == nil)
    }
}
