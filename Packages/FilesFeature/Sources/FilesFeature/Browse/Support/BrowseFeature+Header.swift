import CoreModels
import DesignSystem
import FilesSupport
import Localization

extension BrowseFeature.State {
    var headerSubtitle: String? {
        #if os(macOS)
            isSearching || directoryPath.isEmpty ? nil : FolderContentSummary.text(for: filteredItems)
        #else
            Device.isPhone && directoryPath.isEmpty ? accountCaption : nil
        #endif
    }

    var accountCaption: String? {
        guard accounts.count > 1, let account = accounts.first(where: \.isActive) else { return nil }
        return account.serverSubtitle.map { L10n.Common.pair(account.displayName, $0) } ?? account.displayName
    }

    var headerCrumbs: [PathCrumb] {
        let trail = PathCrumb.trail(for: directoryPath, title: title, shareName: shareName)
        return trail.count >= FolderContentSummary.minimumCrumbs ? trail : []
    }
}
