@testable import FilesFeature
import Testing

@Suite("DeviceNetworkClient")
struct DeviceNetworkClientTests {
    @Test("A fixed client reports its network", arguments: [DeviceNetwork.connected, .disconnected])
    func fixedReportsNetwork(network: DeviceNetwork) async {
        var seen: [DeviceNetwork] = []
        for await value in DeviceNetworkClient.fixed(network).updates() {
            seen.append(value)
            break
        }
        #expect(seen == [network])
    }
}
