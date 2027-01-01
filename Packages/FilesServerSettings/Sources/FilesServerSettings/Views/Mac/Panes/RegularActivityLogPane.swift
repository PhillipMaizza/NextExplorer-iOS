import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Localization
import SwiftUI

private enum Metrics {
    static let timeWidth: CGFloat = 100
    static let actorWidth: CGFloat = 120
    static let addressWidth: CGFloat = 140
    static let outcomeWidth: CGFloat = .size96
    static let rowMinHeight: CGFloat = .size40
}

/// The Activity Log pane: the switch and retention, the filters, the lines of the log, and
/// emptying it.
public struct RegularActivityLogPane: View {
    @Bindable var store: StoreOf<ActivityLogFeature>
    @Environment(\.locale) private var locale

    public init(store: StoreOf<ActivityLogFeature>) {
        self.store = store
    }

    public var body: some View {
        RegularAdminPane(
            isUnavailable: store.isUnavailable,
            unavailableMessage: L10n.ActivityLog.unavailable,
            failureMessage: store.phase.errorMessage,
            isLoadingFirstTime: isLoadingFirstTime,
            onAppear: { store.send(.onAppear) }
        ) {
            settingsGroup
            if !store.isLogEnabled, store.phase == .loaded {
                DSNote(L10n.ActivityLog.off, kind: .info)
            }
            #if os(macOS)
                RegularActivityLogSearch(store: store)
            #endif
            if store.isLogEnabled || !store.events.isEmpty || store.phase == .loading {
                eventsTable
            }
            if let error = store.listError ?? store.morePhase.errorMessage {
                DSNote(error, kind: .error)
            }
        }
        .activityLogClearAlert(store)
    }

    private var settingsGroup: some View {
        FormGroup {
            RegularSwitchRow(L10n.ActivityLog.enabled, isOn: $store.draft.isEnabled.sending(\.enabledChanged))
            FormRow(SettingsUnit.days.labelled(L10n.ActivityLog.retention, locale: locale)) {
                RegularStepper(
                    label: L10n.ActivityLog.retention,
                    value: store.retentionDays ?? ActivitySettings.defaultRetentionDays,
                    range: ActivitySettings.retentionRange,
                    step: 1
                ) { store.send(.retentionChanged(String($0))) }
                    .disabled(!store.draft.isEnabled)
            }
            if !store.isRetentionValid {
                DSNote(L10n.ActivityLog.retentionInvalid, kind: .error)
            }
            FormRow {
                FormRowTitle(title: L10n.ActivityLog.clear, subtitle: L10n.ActivityLog.clearMessage)
            } control: {
                Button(L10n.ActivityLog.clearButton, role: .destructive) { store.send(.clearButtonTapped) }
                    .buttonStyle(.ds(.secondary, isLoading: store.clearPhase.isRunning))
                    .disabled(!store.canClear)
            }
        }
        .disabled(store.isSavingSettings)
    }

    private var isLoadingFirstTime: Bool {
        store.phase == .loading && store.events.isEmpty
    }

    private var eventsTable: some View {
        VStack(alignment: .leading, spacing: .space16) {
            if store.events.isEmpty, store.phase == .loaded {
                DSTableEmptyLine(
                    store.submittedFilter == ActivityFilter() ? L10n.ActivityLog.none : L10n.ActivityLog.noMatches
                )
            } else {
                ForEach(isLoadingFirstTime ? [ServerSettingsPlaceholder.activity] : store.eventDays) { day in
                    FormGroup(day.title) {
                        ForEach(day.events) { RegularActivityEventRow(event: $0) }
                    }
                }
                if store.canLoadMore {
                    Button { store.send(.loadMoreButtonTapped) } label: {
                        Text(L10n.ActivityLog.more)
                            .type(.body2(.semibold), style: .secondary)
                            .padding(.horizontal, .space16)
                            .padding(.vertical, .space8)
                    }
                    .buttonStyle(.plain)
                    .disabled(store.isLoadingMore)
                }
            }
        }
    }
}

private struct RegularActivityEventRow: View {
    let event: ActivityEvent

    private var summary: String {
        ServerSettingsMetrics.joined([ActivityActionLabel.title(for: event.action), event.target].compactMap { $0 })
    }

    private var summaryText: some View {
        #if os(macOS)
            Text(summary)
                .type(.body2(.semibold))
        #else
            VStack(alignment: .leading, spacing: .space2) {
                Text(ActivityActionLabel.title(for: event.action))
                    .type(.body2(.semibold))
                if let target = event.target {
                    Text(target)
                        .type(.body3(.regular), style: .secondary)
                        .truncationMode(.middle)
                }
            }
            .padding(.vertical, .space8)
        #endif
    }

    var body: some View {
        HStack(spacing: DSTableMetrics.columnSpacing) {
            Text(event.timeLine ?? "")
                .type(.body2(.regular), style: .secondary)
                .frame(width: Metrics.timeWidth, alignment: .leading)
            Text(event.actor ?? "")
                .type(.body2(.regular), style: .secondary)
                .frame(width: Metrics.actorWidth, alignment: .leading)
            summaryText
                .frame(maxWidth: .infinity, alignment: .leading)
            #if os(macOS)
                Text(event.ip ?? "")
                    .type(.body3(.regular), style: .secondary)
                    .monospaced()
                    .frame(width: Metrics.addressWidth, alignment: .leading)
            #endif
            DSChip(text: event.outcome.title, tone: event.outcome.chipTone)
                .frame(width: Metrics.outcomeWidth, alignment: .trailing)
        }
        .lineLimit(1)
        .padding(.horizontal, .space16)
        .frame(minHeight: Metrics.rowMinHeight)
        .accessibilityElement(children: .combine)
    }
}

#Preview("Events") {
    let settings = ActivitySettings(isEnabled: true, retentionDays: 90)
    var state = ActivityLogFeature.State(serverURL: ServerSettingsPreview.serverURL)
    state.loadedSettings = settings
    state.draft.isEnabled = settings.isEnabled
    state.events = PreviewEvents.all
    state.isLogEnabled = true
    state.phase = .loaded
    return RegularActivityLogPane(store: Store(initialState: state) { ActivityLogFeature() } withDependencies: {
        $0.filesClient.fetchSystemSettings = { _ in SystemSettings(activity: settings) }
    })
}

#Preview("Failed") {
    var state = ActivityLogFeature.State(serverURL: ServerSettingsPreview.serverURL)
    state.phase = .failed(ServerSettingsPreview.errorMessage)
    return RegularActivityLogPane(store: Store(initialState: state) { ActivityLogFeature() } withDependencies: {
        $0.filesClient.fetchSystemSettings = { _ in throw FilesClientError.offline }
    })
}
