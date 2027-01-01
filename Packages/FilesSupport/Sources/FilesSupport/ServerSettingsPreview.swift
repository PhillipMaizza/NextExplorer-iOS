import CoreModels
import Foundation
import SampleData

public enum ServerSettingsPreview {
    public static let serverURL = SampleServer.filesURL
    public static let errorMessage = "The server could not be reached."
    static let excludedPaths = ExcludedPaths(
        paths: [SampleName.backups, SampleName.tmpCache],
        environmentPaths: [SampleName.nodeModules]
    )
}
