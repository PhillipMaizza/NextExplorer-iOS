import CoreModels
import Testing

struct LocalNetworkHostTests {
    @Test(arguments: [
        "192.168.1.20", "10.0.0.5", "172.16.0.1", "172.31.255.1", "169.254.3.4",
        "nas.local", "NAS.LOCAL", "files.lan", "nas", "fe80::1", "[fd12:3456::1]",
    ])
    func localHosts(host: String) {
        #expect(LocalNetworkHost.contains(host))
    }

    @Test(arguments: [
        "files.example.com",
        "8.8.8.8",
        "172.32.0.1",
        "172.15.0.1",
        "192.169.1.1",
        "2001:db8::1",
        "localhost",
        ""
    ])
    func otherHosts(host: String) {
        #expect(!LocalNetworkHost.contains(host))
    }

    @Test func missingHost() {
        #expect(!LocalNetworkHost.contains(nil))
    }
}
