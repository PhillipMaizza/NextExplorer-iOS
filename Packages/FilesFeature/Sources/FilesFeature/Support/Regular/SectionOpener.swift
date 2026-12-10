import SwiftUI

@MainActor
final class SectionOpener {
    private let open: () -> Void

    init(_ open: @escaping () -> Void) {
        self.open = open
    }

    func callAsFunction() {
        open()
    }
}

extension EnvironmentValues {
    @Entry var showBrowse: SectionOpener?
    @Entry var showOffline: SectionOpener?
    @Entry var serverHost: String?
}
