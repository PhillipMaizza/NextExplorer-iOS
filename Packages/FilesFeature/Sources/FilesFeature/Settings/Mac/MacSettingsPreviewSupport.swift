import CoreModels
import Foundation

extension SettingsFeature.State {
    static var macPreview: Self {
        Self(
            serverURL: SampleServer.url,
            user: User.previewAdmin
        )
    }
}
