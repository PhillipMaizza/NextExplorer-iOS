@testable import FilesSupport
import Localization
import Testing

struct GuideStatusTests {
    @Test("Each failure maps to the code or words the guide shows", arguments: [
        (ListingFailedVariant.folderMissing, "", "404"),
        (.noAccess, "", "403"),
        (.serverProblem, L10n.Error.server(503), "503"),
        (.other, L10n.Error.server(500), "500"),
        (.offline, "", L10n.Tab.offline),
        (.unreachable, "", L10n.EmptyGuide.noResponse),
    ])
    func chip(variant: ListingFailedVariant, message: String, expected: String) {
        #expect(variant.status(message: message)?.chip == expected)
    }

    @Test(
        "A failure without a code in its message has no status",
        arguments: [ListingFailedVariant.serverProblem, .other]
    )
    func noCode(variant: ListingFailedVariant) {
        #expect(variant.status(message: L10n.Error.decoding) == nil)
    }

    @Test("Known codes are named, others show only the code", arguments: [
        (404, L10n.EmptyGuide.status404),
        (503, L10n.EmptyGuide.status503),
        (507, nil),
    ])
    func name(code: Int, expected: String?) {
        #expect(GuideStatus.code(code).name == expected)
    }
}
