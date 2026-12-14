import Foundation
import TestUtils

public enum SettingsTestSupport {
    public static let serverURL: URL = {
        guard let url = URL(string: TestHost.serverURLString) else {
            preconditionFailure("The test server URL literal is valid")
        }
        return url
    }()
}
