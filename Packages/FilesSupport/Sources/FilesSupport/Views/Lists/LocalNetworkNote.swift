#if os(iOS)
    import DesignSystem
    import Localization
    import SwiftUI
    import UIKit

    public struct LocalNetworkNote: View {
        @Environment(\.openURL) private var openURL

        public init() {}

        public var body: some View {
            DSNote(
                L10n.EmptyGuide.localNetworkBlocked,
                kind: .warning,
                actionTitle: L10n.Common.openSettings,
                actionStyle: .link
            ) {
                URL(string: UIApplication.openSettingsURLString).map { openURL($0) }
            }
        }
    }

    #Preview {
        LocalNetworkNote().padding()
    }
#endif
