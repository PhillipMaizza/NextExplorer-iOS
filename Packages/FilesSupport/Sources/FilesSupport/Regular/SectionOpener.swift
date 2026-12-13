import SwiftUI

@MainActor
public final class SectionOpener {
    private let open: () -> Void

    public init(_ open: @escaping () -> Void) {
        self.open = open
    }

    public func callAsFunction() {
        open()
    }
}

public extension EnvironmentValues {
    @Entry var showBrowse: SectionOpener?
    @Entry var showOffline: SectionOpener?
    @Entry var serverHost: String?
}
