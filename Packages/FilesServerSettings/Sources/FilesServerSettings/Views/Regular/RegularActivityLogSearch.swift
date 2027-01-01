import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

public struct RegularActivityLogSearch: View {
    @Bindable var store: StoreOf<ActivityLogFeature>

    public init(store: StoreOf<ActivityLogFeature>) {
        self.store = store
    }

    private var actionLabel: String {
        store.filter.action.map(ActivityActionLabel.title(for:)) ?? L10n.ActivityLog.anyAction
    }

    public var body: some View {
        RegularFilterBar(
            prompt: L10n.ActivityLog.searchPlaceholder,
            query: $store.filter.query.sending(\.queryChanged),
            isNarrowed: store.filter.isNarrowed,
            onSubmit: { store.send(.searchSubmitted) },
            onReset: { store.send(.filtersReset) },
            filters: { filterFields },
            trailing: {
                Button { store.send(.refreshButtonTapped) } label: {
                    if store.refreshPhase == .running {
                        DSSpinner(size: .small)
                    } else {
                        IconKit.retry
                    }
                }
                .buttonStyle(.regularToolbar)
                .accessibilityLabelWithTooltip(L10n.ActivityLog.refresh)
                .disabled(store.refreshPhase == .running)
            }
        )
        .disabled(!store.isLogEnabled && store.events.isEmpty)
    }

    @ViewBuilder
    private var filterFields: some View {
        DialogField(L10n.ActivityLog.filterAction) {
            DSPopup(
                L10n.ActivityLog.filterAction,
                valueLabel: actionLabel,
                selection: $store.filter.action.sending(\.actionFilterChanged),
                shouldFillWidth: true
            ) {
                Text(L10n.ActivityLog.anyAction).tag(String?.none)
                ForEach(store.actions, id: \.self) { action in
                    Text(ActivityActionLabel.title(for: action)).tag(String?.some(action))
                }
            }
        }
        DialogField(L10n.ActivityLog.filterOutcome) {
            DSPopup(
                L10n.ActivityLog.filterOutcome,
                valueLabel: store.filter.outcome.filterTitle,
                selection: $store.filter.outcome.sending(\.outcomeFilterChanged),
                shouldFillWidth: true
            ) {
                Text(L10n.ActivityLog.anyOutcome).tag(ActivityOutcome?.none)
                Text(L10n.ActivityLog.outcomeOk).tag(ActivityOutcome?.some(.ok))
                Text(L10n.ActivityLog.outcomeRefused).tag(ActivityOutcome?.some(.refused))
            }
        }
    }
}

#Preview("Activity search") {
    var state = ActivityLogFeature.State(serverURL: ServerSettingsPreview.serverURL)
    state.isLogEnabled = true
    state.phase = .loaded
    return RegularActivityLogSearch(store: Store(initialState: state) { EmptyReducer() })
        .padding()
        .background(Color.regularCard)
}
