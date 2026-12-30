import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

public struct RegularVersionedFilesSearch: View {
    @Bindable var store: StoreOf<VersionedFilesFeature>

    public init(store: StoreOf<VersionedFilesFeature>) {
        self.store = store
    }

    public var body: some View {
        RegularFilterBar(
            prompt: L10n.VersionedFiles.searchPlaceholder,
            query: $store.filter.query.sending(\.queryChanged),
            isNarrowed: store.filter.isNarrowed,
            onSubmit: { store.send(.searchSubmitted) },
            onReset: { store.send(.filtersReset) },
            filters: { filterFields },
            trailing: { EmptyView() }
        )
        .disabled(store.isFilterDisabled)
    }

    @ViewBuilder
    private var filterFields: some View {
        if let zones = store.page?.zones, !zones.isEmpty {
            DialogField(L10n.VersionedFiles.zone) {
                DSPopup(
                    L10n.VersionedFiles.zone,
                    valueLabel: zones.first { $0.id == store.filter.zoneID }
                        .map(VersionedFileWords.zone) ?? L10n.VersionedFiles.anyZone,
                    selection: $store.filter.zoneID.sending(\.zoneFilterChanged),
                    shouldFillWidth: true
                ) {
                    Text(L10n.VersionedFiles.anyZone).tag(String?.none)
                    ForEach(zones) { zone in
                        Text(VersionedFileWords.zone(zone)).tag(String?.some(zone.id))
                    }
                }
            }
        }
        DialogField(L10n.VersionedFiles.stateHeader) {
            DSPopup(
                L10n.VersionedFiles.stateHeader,
                valueLabel: VersionedFileWords.state(store.filter.state),
                selection: $store.filter.state.sending(\.stateFilterChanged),
                shouldFillWidth: true
            ) {
                Text(L10n.VersionedFiles.anyState).tag(VersionedFileState?.none)
                ForEach(VersionedFileState.allCases, id: \.self) { state in
                    Text(VersionedFileWords.state(state)).tag(VersionedFileState?.some(state))
                }
            }
        }
        DialogField(L10n.Sort.sheetTitle) {
            DSPopup(
                L10n.Sort.sheetTitle,
                valueLabel: VersionedFileWords.sort(store.filter.sort),
                selection: $store.filter.sort.sending(\.sortChanged),
                shouldFillWidth: true
            ) {
                ForEach(VersionedFileSort.allCases, id: \.self) { sort in
                    Text(VersionedFileWords.sort(sort)).tag(sort)
                }
            }
        }
    }
}

#Preview("Versions search") {
    var state = VersionedFilesFeature.State(serverURL: ServerSettingsPreview.serverURL)
    state.page = PreviewVersions.page
    state.phase = .loaded
    return RegularVersionedFilesSearch(store: Store(initialState: state) { EmptyReducer() })
        .padding()
        .background(Color.regularCard)
}
