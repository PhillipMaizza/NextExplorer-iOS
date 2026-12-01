@testable import FilesFeature
import Localization
import Testing

@MainActor
struct TipJarDialogTests {
    @Test
    func everyTierHasItsOwnNote() {
        #expect(TipJarDialog.note(for: TipProductID.coffee) == L10n.TipJar.noteCoffee)
        #expect(TipJarDialog.note(for: TipProductID.cake) == L10n.TipJar.noteCake)
        #expect(TipJarDialog.note(for: TipProductID.generous) == L10n.TipJar.noteGenerous)
        #expect(Set(TipProductID.all.map(TipJarDialog.note(for:))).count == TipProductID.all.count)
    }

    @Test
    func theFeaturedTierIsOneOfTheProducts() {
        #expect(TipProductID.all.contains(TipProductID.featured))
    }
}
