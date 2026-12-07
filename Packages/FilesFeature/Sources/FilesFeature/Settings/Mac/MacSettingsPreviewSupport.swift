import CoreModels
import Foundation

extension SettingsFeature.State {
    /// A signed in admin, for the Mac Settings tab previews.
    static var macPreview: Self {
        Self(
            serverURL: SampleServer.url,
            user: User.previewAdmin
        )
    }
}
