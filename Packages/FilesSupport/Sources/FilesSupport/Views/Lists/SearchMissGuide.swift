import DesignSystem
import Localization
import SwiftUI

public struct SearchMissGuide: View {
    private let message: String
    private let onClear: (() -> Void)?
    @Environment(\.isRegularLayout) private var isRegularLayout

    public init(message: String, onClear: (() -> Void)? = nil) {
        self.message = message
        self.onClear = onClear
    }

    public var body: some View {
        let parts = EmptyStateView.headlineAndDetail(message)
        EmptyGuide(title: parts.headline) {
            EmptyGuideTile(icon: IconKit.search)
        } detail: {
            GuideBody(parts.detail ?? L10n.EmptyGuide.searchNoMatchesAnywhereTip)
        } actions: {
            if let onClear {
                GuideButton(L10n.EmptyGuide.clearSearch, role: .secondary, action: onClear)
                    .padding(.top, isRegularLayout ? .space12 : .zero)
            }
        }
    }
}

#Preview {
    SearchMissGuide(message: L10n.EmptyState.noSearchMatches("invoice"), onClear: {})
}
