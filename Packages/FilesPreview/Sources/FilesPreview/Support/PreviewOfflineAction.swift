import SwiftUI

/// The Available Offline button of a preview's action bar: what it shows for the file on screen and
/// what a tap does.
public struct PreviewOfflineAction: Sendable {
    let isOn: Bool
    let toggle: @MainActor () -> Void

    public init(
        isOn: Bool,
        toggle: @escaping @MainActor () -> Void
    ) {
        self.isOn = isOn
        self.toggle = toggle
    }
}

public extension EnvironmentValues {
    @Entry var previewOffline: PreviewOfflineAction?
}

public extension EnvironmentValues {
    @Entry var canExportPreview: Bool = true
}
