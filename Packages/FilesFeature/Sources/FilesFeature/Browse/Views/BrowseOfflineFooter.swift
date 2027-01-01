import DesignSystem
import FilesSupport
import Localization
import SwiftUI

/// "Showing a saved copy" notice under the last row or cell on a phone. Mac and iPad show
/// `SavedCopyBanner` over the list instead.
struct BrowseOfflineFooter: View {
    let dataSource: BrowseFeature.DataSource
    var isListRow = false
    @Environment(\.isRegularLayout) private var isRegularLayout

    var body: some View {
        if !isRegularLayout, case let .cached(fetchedAt) = dataSource {
            let notice = DSNote(
                L10n.Browse.offlineBannerDetail(OfflineRelativeTime.string(from: fetchedAt)),
                kind: .warning
            )
            .padding(.horizontal, .space16)
            .padding(.top, .space12)
            if isListRow {
                notice
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            } else {
                notice
            }
        }
    }
}

#Preview("Saved copy") {
    BrowseOfflineFooter(dataSource: .cached(fetchedAt: .now.addingTimeInterval(-3600)))
        .environment(\.screen, .phone)
}

#Preview("Live") {
    BrowseOfflineFooter(dataSource: .live)
}
