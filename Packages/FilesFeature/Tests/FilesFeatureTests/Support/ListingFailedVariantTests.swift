import CoreModels
@testable import FilesFeature
@testable import FilesSupport
import FilesSupportTestSupport
import Localization
import NetworkClient
import Testing
import TestUtils

@MainActor
struct ListingFailedVariantTests {
    @Test(
        "A failed list explains the cause, and an unreachable server reads as offline without a network",
        arguments: [
            (LoadFailure.unreachable, DeviceNetwork.connected, ListingFailedVariant.unreachable),
            (.unreachable, .disconnected, .offline),
            (.serverProblem, .connected, .serverProblem),
            (.serverProblem, .disconnected, .serverProblem),
            (.noAccess, .disconnected, .noAccess),
            (.clientCertificate, .connected, .clientCertificate),
            (.sessionExpired, .connected, .other),
            (.other, .disconnected, .other),
        ]
    )
    func variant(reason: LoadFailure, network: DeviceNetwork, expected: ListingFailedVariant) {
        #expect(ListingFailedVariant(reason, network: network) == expected)
    }

    @Test("An expired session is named where the screen can sign in again")
    func expiredSession() {
        let variant = ListingFailedVariant(.sessionExpired, network: .connected, canSignInAgain: true)
        #expect(variant == .sessionExpired)
    }

    @Test(
        "Only a server that may be down offers checks and the Offline tab, no access and others do not",
        arguments: [
            (ListingFailedVariant.offline, false, true),
            (.unreachable, true, true),
            (.serverProblem, false, true),
            (.noAccess, false, false),
            (.other, false, false),
        ]
    )
    func actions(variant: ListingFailedVariant, hasChecks: Bool, offersOffline: Bool) {
        #expect(variant.hasChecks == hasChecks)
        #expect(variant.shouldOfferOffline == offersOffline)
    }

    @Test("The checks name the network and the VPN, then the server when its host is known")
    func checksListTheServerOnlyWithAHost() {
        let withoutHost = ListingFailedVariant.unreachable.checks(serverHost: nil)
        #expect(withoutHost == [L10n.EmptyGuide.listFailedNetwork, L10n.EmptyGuide.listFailedVPN])

        let withHost = ListingFailedVariant.unreachable.checks(serverHost: TestHost.server)
        #expect(withHost == withoutHost + [L10n.EmptyGuide.listFailedServer(TestHost.server)])
    }

    @Test(
        "A saved copy reads as a server problem only when the server answered with one",
        arguments: [
            (BrowseFeature.ListingFailure?.none, LoadFailure.unreachable),
            (.folderMissing, .unreachable),
            (.serverProblem(statusCode: HTTPStatus.internalServerError.rawValue), .serverProblem),
        ]
    )
    func savedCopyFailure(listingFailure: BrowseFeature.ListingFailure?, expected: LoadFailure) {
        var state = BrowseFixtures.state(TestFolder.docs, title: TestFolder.docs)
        state.listingFailure = listingFailure
        #expect(state.savedCopyFailure == expected)
    }

    @Test(
        "Search hits name a received share only while that share is open",
        arguments: [
            (
                "\(TestPath.receivedShare)/\(TestFolder.docs)",
                TestFolder.holiday,
                [TestPath.receivedShare: TestFolder.holiday]
            ),
            (TestPath.receivedShare, nil, [:]),
            ("\(TestPath.personalSpace)/\(TestFolder.docs)", TestFolder.holiday, [:]),
        ]
    )
    func receivedShareNames(path: String, shareName: String?, expected: [String: String]) {
        var state = BrowseFixtures.state(path, title: TestFolder.docs)
        state.shareName = shareName
        #expect(state.receivedShareNames == expected)
    }
}
