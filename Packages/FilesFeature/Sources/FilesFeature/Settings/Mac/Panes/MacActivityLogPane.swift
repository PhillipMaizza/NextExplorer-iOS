import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Localization
import SwiftUI

private enum Metrics {
    static let searchWidth: CGFloat = 240
    static let timeWidth: CGFloat = 100
    static let actorWidth: CGFloat = 120
    static let addressWidth: CGFloat = 140
    static let outcomeWidth: CGFloat = .size96
    static let rowMinHeight: CGFloat = .size40
    static let dateStyle = Date.FormatStyle.dateTime.day().month(.abbreviated).hour().minute()
}

/// The Activity Log pane: the switch and retention, the filters, the lines of the log, and
/// emptying it.
struct MacActivityLogPane: View {
    @Bindable var store: StoreOf<ActivityLogFeature>

    var body: some View {
        MacAdminPane(
            isUnavailable: store.isUnavailable,
            unavailableMessage: L10n.ActivityLog.unavailable,
            failureMessage: store.phase.errorMessage,
            isLoadingFirstTime: store.phase == .loading && store.events.isEmpty,
            onAppear: { store.send(.onAppear) }
        ) {
            settingsGroup
            if !store.isLogEnabled {
                DSNote(L10n.ActivityLog.off, kind: .info)
            }
            filtersRow
            if store.isLogEnabled || !store.events.isEmpty {
                eventsTable
            }
            if let error = store.bannerError {
                DSNote(error, kind: .error)
            }
        }
        .activityLogClearAlert(store)
    }

    private var settingsGroup: some View {
        FormGroup {
            MacSwitchRow(L10n.ActivityLog.enabled, isOn: $store.draft.isEnabled.sending(\.enabledChanged))
            FormRow(L10n.ActivityLog.retention) {
                MacStepper(
                    label: L10n.ActivityLog.retention,
                    value: store.retentionDays ?? ActivitySettings.defaultRetentionDays,
                    range: ActivitySettings.retentionRange,
                    step: 1
                ) { store.send(.retentionChanged(String($0))) }
                    .disabled(!store.draft.isEnabled)
            }
            if !store.isRetentionValid {
                FormRow(L10n.ActivityLog.retentionInvalid) { EmptyView() }
                    .foregroundStyle(Color.negativeText)
            }
        }
        .disabled(store.isSavingSettings)
    }

    private var actionLabel: String {
        store.filter.action.map(ActivityActionLabel.title(for:)) ?? L10n.ActivityLog.anyAction
    }

    private var outcomeLabel: String {
        switch store.filter.outcome {
        case .none: L10n.ActivityLog.anyOutcome
        case .ok: L10n.ActivityLog.outcomeOk
        case .refused: L10n.ActivityLog.outcomeRefused
        }
    }

    private var filtersRow: some View {
        HStack(spacing: .space8) {
            RegularTextField(
                L10n.ActivityLog.searchPlaceholder,
                text: $store.filter.query.sending(\.queryChanged),
                prompt: L10n.ActivityLog.searchPlaceholder
            )
            .autocorrectionDisabled()
            .onSubmit { store.send(.searchSubmitted) }
            .frame(width: Metrics.searchWidth)
            DSPopup(
                L10n.ActivityLog.filterAction,
                valueLabel: actionLabel,
                selection: $store.filter.action.sending(\.actionFilterChanged)
            ) {
                Text(L10n.ActivityLog.anyAction).tag(String?.none)
                ForEach(store.actions, id: \.self) { action in
                    Text(ActivityActionLabel.title(for: action)).tag(String?.some(action))
                }
            }
            DSPopup(
                L10n.ActivityLog.filterOutcome,
                valueLabel: outcomeLabel,
                selection: $store.filter.outcome.sending(\.outcomeFilterChanged)
            ) {
                Text(L10n.ActivityLog.anyOutcome).tag(ActivityOutcome?.none)
                Text(L10n.ActivityLog.outcomeOk).tag(ActivityOutcome?.some(.ok))
                Text(L10n.ActivityLog.outcomeRefused).tag(ActivityOutcome?.some(.refused))
            }
            Spacer(minLength: .zero)
            MacRefreshButton(phase: store.refreshPhase) { store.send(.refreshTapped) }
        }
        .disabled(!store.isLogEnabled && store.events.isEmpty)
    }

    private var eventsTable: some View {
        VStack(alignment: .leading, spacing: .zero) {
            if store.events.isEmpty, store.phase == .loaded {
                DSTableEmptyLine(
                    store.submittedFilter == ActivityFilter() ? L10n.ActivityLog.none : L10n.ActivityLog.noMatches
                )
            } else {
                ForEach(Array(store.events.enumerated()), id: \.element.id) { index, event in
                    MacActivityEventRow(event: event, isShaded: index.isMultiple(of: 2))
                }
                if store.canLoadMore {
                    Button { store.send(.loadMoreTapped) } label: {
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

struct MacActivityLogHeaderButtons: View {
    let store: StoreOf<ActivityLogFeature>

    var body: some View {
        if !store.isUnavailable, store.phase.errorMessage == nil {
            HStack(spacing: .space8) {
                Button(L10n.ActivityLog.clear, role: .destructive) { store.send(.clearTapped) }
                    .buttonStyle(.macDS(.secondary))
                    .disabled(store.clearPhase.isRunning || store.events.isEmpty && store
                        .submittedFilter == ActivityFilter())
                MacPaneSaveButton(
                    title: L10n.ActivityLog.saveButton,
                    isSaving: store.isSavingSettings,
                    isEnabled: store.isSaveSettingsEnabled
                ) { store.send(.saveSettingsTapped) }
            }
        }
    }
}

private struct MacRefreshButton: View {
    let phase: ActivityLogFeature.RefreshPhase
    let action: () -> Void
    @Environment(\.macTextScale) private var scale

    private var isIdle: Bool {
        phase == .idle
    }

    private var isDone: Bool {
        phase == .done
    }

    var body: some View {
        let side = ControlHeight.small.points(scale: scale)
        Button(action: action) {
            ZStack {
                Text(L10n.ActivityLog.refresh)
                    .type(.label4)
                    .lineLimit(1)
                    .opacity(isIdle ? 1 : 0)
                switch phase {
                case .idle:
                    EmptyView()
                case .running:
                    RegularSpinner()
                case .done:
                    IconKit.checkmark
                        .iconFrame(.iconXSmall)
                        .bold()
                }
            }
            .foregroundStyle(isDone ? Color.white : Color.macChromeText)
            .padding(.horizontal, isIdle ? .space12 : .zero)
            .frame(width: isIdle ? nil : side, height: side)
            .background(
                Capsule(style: .continuous)
                    .fill(isDone ? Color.positive : Color.macButtonRaised)
                    .elevation(.level1)
            )
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(DSPressableButtonStyle())
        .allowsHitTesting(isIdle)
        .fixedSize()
        .animation(DSMotion.controlMorph, value: phase)
        .accessibilityLabel(L10n.ActivityLog.refresh)
    }
}

private struct MacActivityEventRow: View {
    let event: ActivityEvent
    let isShaded: Bool

    private var summary: String {
        ServerSettingsMetrics.joined([ActivityActionLabel.title(for: event.action), event.target].compactMap { $0 })
    }

    private var time: String {
        guard let date = event.date else { return "" }
        return Calendar.current.isDateInToday(date)
            ? date.formatted(date: .omitted, time: .shortened)
            : date.formatted(Metrics.dateStyle)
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
            Text(time)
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
            Group {
                switch event.outcome {
                case .ok: DSChip(text: L10n.ActivityLog.outcomeOk, tone: .green)
                case .refused: DSChip(text: L10n.ActivityLog.outcomeRefused, tone: .red)
                }
            }
            .frame(width: Metrics.outcomeWidth, alignment: .trailing)
        }
        .lineLimit(1)
        .frame(minHeight: Metrics.rowMinHeight)
        .macTableRow(isShaded: isShaded)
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
    return MacActivityLogPane(store: Store(initialState: state) { ActivityLogFeature() } withDependencies: {
        $0.filesClient.fetchSystemSettings = { _ in SystemSettings(activity: settings) }
    })
}

#Preview("Failed") {
    var state = ActivityLogFeature.State(serverURL: ServerSettingsPreview.serverURL)
    state.phase = .failed(ServerSettingsPreview.errorMessage)
    return MacActivityLogPane(store: Store(initialState: state) { ActivityLogFeature() } withDependencies: {
        $0.filesClient.fetchSystemSettings = { _ in throw FilesClientError.offline }
    })
}
