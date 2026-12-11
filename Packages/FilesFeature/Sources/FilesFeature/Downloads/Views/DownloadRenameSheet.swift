import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

private struct DownloadRenameSheet: ViewModifier {
    @Bindable var store: StoreOf<OfflineTabFeature>

    func body(content: Content) -> some View {
        content
            .dsSheet(item: $store.renameItem) { item in
                NameInputSheet(
                    icon: IconKit.rename,
                    title: L10n.Browse.renameTitle,
                    placeholder: L10n.Browse.renameNamePlaceholder,
                    confirmTitle: L10n.Common.save,
                    initialName: item.fileName,
                    isBusy: false,
                    onConfirm: { store.send(.savedFile(.renameConfirmed($0))) },
                    onCancel: { store.send(.savedFile(.renameCancelled)) }
                )
            }
    }
}

extension View {
    func downloadRenameSheet(store: StoreOf<OfflineTabFeature>) -> some View {
        modifier(DownloadRenameSheet(store: store))
    }
}

#Preview("Rename") {
    var state = OfflineTabFeature.State()
    state.renameItem = LocalDownload(
        url: URL(fileURLWithPath: "/tmp/report.pdf"),
        fileName: SampleName.reportPDF,
        size: 1_200_000,
        modifiedDate: Date()
    )
    return Color.clear.downloadRenameSheet(store: Store(initialState: state) { OfflineTabFeature() })
}
