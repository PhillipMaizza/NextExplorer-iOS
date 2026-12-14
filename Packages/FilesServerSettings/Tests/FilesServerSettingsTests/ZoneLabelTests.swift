import Localization
import Testing

struct ZoneLabelTests {
    @Test(arguments: ["phillip", "Media", "ab"])
    func theTrashAndVersionedFilesZoneWordsAreTheSameText(_ name: String) {
        #expect(L10n.TrashSettings.zoneKindPersonal(name) == L10n.VersionedFiles.zoneKindPersonal(name))
        #expect(L10n.TrashSettings.zoneKindUserVolume(name) == L10n.VersionedFiles.zoneKindUserVolume(name))
    }
}
