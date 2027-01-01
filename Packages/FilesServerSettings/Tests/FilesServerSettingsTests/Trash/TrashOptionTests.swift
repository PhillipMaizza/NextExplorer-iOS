import CoreModels
@testable import FilesServerSettings
import Testing

struct TrashOptionTests {
    @Test
    func onlyASettingThatIsOnSaysWhatItKeeps() {
        let options = TrashOption.options(
            trash: TrashSettings(isEnabled: false),
            versions: VersionsSettings(maxPerFile: 12)
        )

        #expect(options.map(\.isOn) == [false, true])
        #expect(options[0].summary == nil)
        #expect(options[1].summary?.contains("12") == true)
    }

    @Test
    func aSettingTheServerDidNotSendHasNoRow() {
        #expect(TrashOption.options(trash: nil, versions: VersionsSettings()).map(\.id) == [.versions])
    }
}
