import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Localization
import NXTSwiftUI
import SwiftUI

/// The label for a kind of event, in the reader's language. The server names them `share.download`
/// and the like, so one this app has never heard of falls back to its own name.
enum ActivityActionLabel {
    static func title(for action: String) -> String {
        switch action {
        case "sign-in": L10n.ActivityLog.actionSignIn
        case "sign-out": L10n.ActivityLog.actionSignOut
        case "account.password": L10n.ActivityLog.actionAccountPassword
        case "account.two-factor": L10n.ActivityLog.actionAccountTwoFactor
        case "account.passkey": L10n.ActivityLog.actionAccountPasskey
        case "account.token": L10n.ActivityLog.actionAccountToken
        case "admin.user": L10n.ActivityLog.actionAdminUser
        case "admin.settings": L10n.ActivityLog.actionAdminSettings
        case "admin.activity-clear": L10n.ActivityLog.actionAdminActivityClear
        case "share.create": L10n.ActivityLog.actionShareCreate
        case "share.delete": L10n.ActivityLog.actionShareDelete
        case "share.download": L10n.ActivityLog.actionShareDownload
        case "share.upload": L10n.ActivityLog.actionShareUpload
        case "file.download": L10n.ActivityLog.actionFileDownload
        case "file.upload": L10n.ActivityLog.actionFileUpload
        case "file.delete": L10n.ActivityLog.actionFileDelete
        case "file.restore": L10n.ActivityLog.actionFileRestore
        case "file.purge": L10n.ActivityLog.actionFilePurge
        case "versions.purge": L10n.ActivityLog.actionVersionsPurge
        default: action
        }
    }
}

/// Admin editor and reader for the activity log, pushed from the Settings admin section.
public struct ActivityLogView: View {
    @Bindable var store: StoreOf<ActivityLogFeature>

    public init(store: StoreOf<ActivityLogFeature>) {
        self.store = store
    }

    public var body: some View {
        ServerSettingsPage(
            title: L10n.ActivityLog.navigationTitle,
            subtitle: L10n.ActivityLog.subtitle,
            unavailableMessage: L10n.ActivityLog.unavailable,
            isUnavailable: store.isUnavailable,
            failureMessage: store.phase.errorMessage,
            errorMessage: store.bannerError,
            isLoadingFirstTime: store.phase == .loading && store.events.isEmpty,
            isBusy: store.isSavingSettings,
            onRefresh: { store.send(.refreshButtonTapped) },
            isRefreshing: store.phase == .loading,
            onAppear: { store.send(.onAppear) }
        ) {
            settingsCard
            searchField
            eventsCard
            clearButton
        }
        .settingsSaveBar(SettingsSaveBar(
            saveTitle: L10n.ActivityLog.saveButton,
            isSaving: store.isSavingSettings,
            isSaveEnabled: store.isSaveSettingsEnabled,
            isDirty: store.isSettingsDirty,
            onSave: { store.send(.saveSettingsButtonTapped) },
            onDiscard: { store.send(.discardSettingsButtonTapped) }
        ))
        .activityLogClearAlert(store)
    }

    @ViewBuilder
    private var settingsCard: some View {
        Card {
            DSToggleRow(
                title: L10n.ActivityLog.enabled,
                subtitle: L10n.ActivityLog.enabledHelp,
                icon: IconKit.time,
                isOn: $store.draft.isEnabled.sending(\.enabledChanged)
            )
        }
        Card(L10n.ActivityLog.retention) {
            VStack(alignment: .leading, spacing: ServerSettingsMetrics.rowSpacing) {
                DSTextField(
                    L10n.ActivityLog.retention,
                    text: $store.draft.retentionText.sending(\.retentionChanged),
                    prompt: Text(String(ActivitySettings.defaultRetentionDays))
                )
                .keyboardType(.numberPad)
                .environment(\.hasOuterFieldLabel, true)
                Text(L10n.Common.defaultValue(String(ActivitySettings.defaultRetentionDays)))
                    .type(.body3(.regular), style: .tertiary)
                if !store.isRetentionValid {
                    DSNote(L10n.ActivityLog.retentionInvalid, kind: .error)
                }
            }
        }
    }

    private var searchField: some View {
        FilterSearchField(
            prompt: L10n.ActivityLog.searchPlaceholder,
            query: $store.filter.query.sending(\.queryChanged),
            isNarrowed: store.filter.isNarrowed,
            onSubmit: { store.send(.searchSubmitted) },
            filters: { filterCards }
        )
    }

    @ViewBuilder
    private var filterCards: some View {
        Card(L10n.ActivityLog.filterAction) {
            ChoiceMenuRow(
                selection: $store.filter.action.sending(\.actionFilterChanged),
                valueTitle: store.filter.action.map(ActivityActionLabel.title(for:)) ?? L10n.ActivityLog.anyAction
            ) {
                Text(L10n.ActivityLog.anyAction).tag(String?.none)
                ForEach(store.actions, id: \.self) { action in
                    Text(ActivityActionLabel.title(for: action)).tag(String?.some(action))
                }
            }
        }
        Card(L10n.ActivityLog.filterOutcome) {
            ChoiceRowList(
                items: [ActivityOutcome?.none, .some(.ok), .some(.refused)],
                title: \.filterTitle,
                isSelected: { store.filter.outcome == $0 },
                edges: .both,
                onSelect: { store.send(.outcomeFilterChanged($0)) }
            )
        }
    }

    @ViewBuilder
    private var eventsCard: some View {
        if !store.isLogEnabled, store.phase == .loaded {
            DSNote(L10n.ActivityLog.off, kind: .warning)
        }
        if store.events.isEmpty {
            if store.isLogEnabled, store.phase == .loaded {
                DSNote(L10n.ActivityLog.none, kind: .warning)
            }
        } else {
            Card {
                FlushRows(edges: store.canLoadMore ? .top : .both) {
                    ForEach(Array(store.events.enumerated()), id: \.element.id) { index, event in
                        if index > 0 {
                            Divider()
                        }
                        eventRow(event)
                    }
                }
                if store.canLoadMore {
                    Button(L10n.ActivityLog.more) {
                        store.send(.loadMoreButtonTapped)
                    }
                    .buttonStyle(.ds(.secondary, width: .full, isLoading: store.isLoadingMore))
                    .formActionAlignment()
                }
            }
        }
    }

    private func eventTitle(_ event: ActivityEvent) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(ActivityActionLabel.title(for: event.action))
                .type(.body2(.semibold), style: .primaryOnSurface)
            if event.outcome == .refused {
                RefusedTag()
            }
        }
    }

    @ViewBuilder
    private func eventDate(_ event: ActivityEvent) -> some View {
        if let date = event.date {
            Text(ServerSettingsFormat.dateAndTime(date))
                .type(.body3(.regular), style: .tertiary)
        }
    }

    private func eventRow(_ event: ActivityEvent) -> some View {
        VStack(alignment: .leading, spacing: .space4) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    eventTitle(event)
                    Spacer(minLength: ServerSettingsMetrics.rowSpacing)
                    eventDate(event)
                }
                VStack(alignment: .leading, spacing: .space4) {
                    eventTitle(event)
                    eventDate(event)
                }
            }
            if let actor = event.actor {
                Text(actor).type(.body3(.regular), style: .secondary)
            }
            if let target = event.target {
                Text(target).type(.body3(.regular), style: .secondary).monospaced()
            }
            if let ip = event.ip {
                Text(L10n.ActivityLog.fromAddress(ip)).type(.body3(.regular), style: .tertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, ServerSettingsMetrics.choiceRowVerticalPadding)
    }

    private var clearButton: some View {
        Button {
            store.send(.clearButtonTapped)
        } label: {
            DSButtonLabel(L10n.ActivityLog.clear, icon: IconKit.delete)
        }
        .buttonStyle(.ds(.failure, width: .full, isLoading: store.clearPhase.isRunning))
        .formActionAlignment()
    }
}

enum PreviewEvents {
    static let all = [
        ActivityEvent(id: "1", at: "2026-11-11T07:00:00.000Z", action: "sign-in", actor: "phillip", ip: "192.168.1.20"),
        ActivityEvent(
            id: "2",
            at: "2026-11-11T06:58:00.000Z",
            action: "sign-in",
            outcome: .refused,
            actor: "intruder@example.com",
            ip: "203.0.113.9"
        ),
        ActivityEvent(
            id: "3",
            at: "2026-11-11T06:30:00.000Z",
            action: "file.delete",
            actor: "phillip",
            target: "Documents/old.txt"
        ),
    ]
}

@MainActor
private func activityPreview(
    events: [ActivityEvent] = PreviewEvents.all,
    isLogEnabled: Bool = true,
    nextBefore: String? = "2026-11-11T06:30:00.000Z",
    phase: DataPhase = .loaded,
    unavailable: Bool = false
) -> some View {
    let settings = ActivitySettings(isEnabled: isLogEnabled, retentionDays: 90)
    return NavigationStack {
        ActivityLogView(store: Store(initialState: {
            var state = ActivityLogFeature.State(serverURL: ServerSettingsPreview.serverURL)
            state.loadedSettings = settings
            state.draft.isEnabled = settings.isEnabled
            state.events = events
            state.actions = ["sign-in", "file.delete"]
            state.isLogEnabled = isLogEnabled
            state.nextBefore = nextBefore
            state.phase = phase
            state.settingsStatus = unavailable ? .unavailable : .ready
            return state
        }()) { ActivityLogFeature() } withDependencies: {
            $0.filesClient
                .fetchSystemSettings = { _ in unavailable ? SystemSettings() : SystemSettings(activity: settings) }
            $0.filesClient.fetchActivity = { _, _, _ in
                if case .failed = phase {
                    throw FilesClientError.offline
                }
                return ActivityPage(
                    events: events,
                    nextBefore: nextBefore,
                    isEnabled: isLogEnabled,
                    actions: ["sign-in", "file.delete"]
                )
            }
        })
    }
}

#Preview("Events") {
    activityPreview()
}

#Preview("Recording off, old lines kept") {
    activityPreview(isLogEnabled: false, nextBefore: nil)
}

#Preview("Nothing recorded yet") {
    activityPreview(events: [], nextBefore: nil)
}

#Preview("Failed") {
    activityPreview(events: [], nextBefore: nil, phase: .failed(ServerSettingsPreview.errorMessage))
}

#Preview("Not an admin") {
    activityPreview(events: [], nextBefore: nil, unavailable: true)
}

extension View {
    func activityLogClearAlert(_ store: StoreOf<ActivityLogFeature>) -> some View {
        dsAlert(isPresented: .shown(store.clearPhase.isConfirming)) {
            DSAlertSheet(
                icon: .delete,
                title: L10n.ActivityLog.clearTitle,
                message: L10n.ActivityLog.clearMessage,
                confirmTitle: L10n.ActivityLog.clearConfirm,
                role: .destructive,
                onConfirm: { store.send(.clearConfirmed) },
                onDismiss: { store.send(.clearCancelled) }
            )
        }
    }
}
