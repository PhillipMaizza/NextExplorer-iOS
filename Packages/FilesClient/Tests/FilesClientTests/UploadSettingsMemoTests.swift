import CoreModels
@testable import FilesClient
import Foundation
import Testing
import TestUtils

struct UploadSettingsMemoTests {
    private let chunked = UploadSettings(isChunkedEnabled: true)

    @Test
    func aFailedReadIsAskedAgainOnTheNextUpload() async {
        let memo = UploadSettingsMemo()
        let first = await memo.settings(for: TestHost.serverURL) { nil }
        let second = await memo.settings(for: TestHost.serverURL) { chunked }

        #expect(first == nil)
        #expect(second == chunked)
    }

    @Test
    func aKnownAnswerIsNotAskedAgainUntilARefresh() async {
        let memo = UploadSettingsMemo()
        _ = await memo.settings(for: TestHost.serverURL) { chunked }
        let kept = await memo.settings(for: TestHost.serverURL) { nil }
        let refreshed = await memo.refresh(for: TestHost.serverURL) { UploadSettings() }

        #expect(kept == chunked)
        #expect(refreshed == UploadSettings())
    }
}
