import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import Foundation
import NXTFoundation

/// The admin activity log: the switch that fills it, how long a line is kept, and the list of
/// what was recorded, with filters and paging. Mirrors the web client's `SettingsActivity.vue`.
@Reducer
public struct ActivityLogFeature {
    @ObservableState
    public struct State: Equatable {
        let serverURL: URL
        var loadedSettings: ActivitySettings?
        var draft = Draft()
        var settingsStatus = SettingsStatus.ready
        var settingsError: String?

        public var events: [ActivityEvent] = []
        var actions: [String] = []
        var isLogEnabled = false
        var nextBefore: String?
        var filter = ActivityFilter()
        /// The filter the list on screen was fetched with. Paging continues from this one, so a
        /// search typed but not submitted never mixes into the next page of the old one.
        public var submittedFilter = ActivityFilter()
        public var phase: DataPhase = .idle
        /// Show more: running, or failed with its message, after the first page landed.
        var morePhase: DataPhase = .idle
        /// A refresh or clear that failed over a list already on screen.
        var listError: String?

        public var clearPhase: ConfirmPhase = .idle
        var refreshPhase: RefreshPhase = .idle

        var canClear: Bool {
            !clearPhase.isRunning && !(events.isEmpty && submittedFilter == ActivityFilter())
        }

        init(serverURL: URL) {
            self.serverURL = serverURL
        }

        struct Draft: Equatable, Sendable {
            var isEnabled = false
            var retentionText = String(ActivitySettings.defaultRetentionDays)
        }

        enum SettingsStatus: Equatable, Sendable {
            case ready
            case unavailable
            case saving
        }

        public var isSavingSettings: Bool {
            settingsStatus == .saving
        }

        public var isUnavailable: Bool {
            settingsStatus == .unavailable
        }

        var retentionDays: Int? {
            guard let days = Int(draft.retentionText.trimmingCharacters(in: .whitespaces)),
                  ActivitySettings.retentionRange.contains(days) else { return nil }
            return days
        }

        var isRetentionValid: Bool {
            retentionDays != nil
        }

        public var isSettingsDirty: Bool {
            guard let loadedSettings else { return false }
            return draft.isEnabled != loadedSettings.isEnabled || retentionDays != loadedSettings.retentionDays
        }

        mutating func resetDraft() {
            guard let loadedSettings else { return }
            draft.isEnabled = loadedSettings.isEnabled
            draft.retentionText = String(loadedSettings.retentionDays)
        }

        public var isSaveSettingsEnabled: Bool {
            isSettingsDirty && isRetentionValid && settingsStatus == .ready
        }

        var canLoadMore: Bool {
            nextBefore != nil && !isLoadingMore
        }

        var isLoadingMore: Bool {
            morePhase == .loading
        }

        /// What the banner says: the settings error first, then the list's, then Show more's.
        var bannerError: String? {
            settingsError ?? listError ?? morePhase.errorMessage
        }
    }

    enum RefreshPhase: Equatable, Sendable {
        case idle
        case running
        case done
    }

    public enum Action: Equatable, Sendable {
        case onAppear
        case settingsResponse(Result<SystemSettings, FilesClientError>)
        case pageResponse(Result<ActivityPage, FilesClientError>, isMore: Bool)
        case enabledChanged(Bool)
        case retentionChanged(String)
        case saveSettingsButtonTapped
        case discardSettingsButtonTapped
        case saveSettingsResponse(Result<ActivitySettings, FilesClientError>)
        case actionFilterChanged(String?)
        case outcomeFilterChanged(ActivityOutcome?)
        case filtersReset
        case queryChanged(String)
        case searchSubmitted
        case refreshButtonTapped
        case refreshSettled
        case loadMoreButtonTapped
        case clearButtonTapped
        case clearCancelled
        case clearConfirmed
        case clearResponse(Result<Bool, FilesClientError>)
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case saved
        }
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.continuousClock) var clock

    private enum CancelID { case settings, page, save, clear, query, refreshSettle }

    private enum Constants {
        static let refreshConfirmation: Duration = .seconds(1.2)
    }

    init() {}

    private func loadPage(_ state: inout State, more: Bool) -> Effect<Action> {
        if more {
            guard state.canLoadMore else { return .none }
            state.morePhase = .loading
        } else {
            state.morePhase = .idle
            state.phase.beginReload()
            state.nextBefore = nil
            state.submittedFilter = state.filter
        }
        state.listError = nil
        let serverURL = state.serverURL
        let filter = state.submittedFilter
        let before = more ? state.nextBefore : nil
        let filesClient = filesClient
        return .api(
            cancelID: CancelID.page,
            operation: { try await filesClient.fetchActivity(serverURL, filter, before) },
            response: { .pageResponse($0, isMore: more) }
        )
    }

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                guard !state.isSavingSettings else { return .none }
                let settings = Effect<Action>.loadSettings(
                    filesClient,
                    serverURL: state.serverURL,
                    cancelID: CancelID.settings,
                    response: { .settingsResponse($0) }
                )
                return .merge(settings, loadPage(&state, more: false))

            case .settingsResponse(.success) where state.isSavingSettings:
                return .none

            case let .settingsResponse(.success(settings)):
                state.settingsStatus = .ready
                guard let activity = settings.activity else {
                    state.settingsStatus = .unavailable
                    return .none
                }
                let untouched = !state.isSettingsDirty
                state.loadedSettings = activity
                if untouched {
                    state.resetDraft()
                }
                return .none

            case let .settingsResponse(.failure(error)):
                state.settingsError = error.userMessage
                return .none

            case let .pageResponse(.success(page), isMore):
                state.phase = .loaded
                state.morePhase = .idle
                state.events = isMore ? state.events + page.events : page.events
                state.actions = page.actions
                state.isLogEnabled = page.isEnabled
                state.nextBefore = page.nextBefore
                guard !isMore, state.refreshPhase == .running else { return .none }
                state.refreshPhase = .done
                let clock = clock
                return .run { send in
                    try await clock.sleep(for: Constants.refreshConfirmation)
                    await send(.refreshSettled)
                }
                .cancellable(id: CancelID.refreshSettle, cancelInFlight: true)

            case let .pageResponse(.failure(error), isMore):
                if !isMore, state.refreshPhase == .running {
                    state.refreshPhase = .idle
                }
                if isMore {
                    state.morePhase = .failed(error.userMessage)
                } else if state.phase.hasLoaded {
                    state.listError = error.userMessage
                } else {
                    state.phase = .failed(error.userMessage)
                }
                return .none

            case let .enabledChanged(isOn):
                state.draft.isEnabled = isOn
                state.settingsError = nil
                return .none

            case let .retentionChanged(text):
                state.draft.retentionText = text.filter(\.isASCIIDigit)
                state.settingsError = nil
                return .none

            case .discardSettingsButtonTapped:
                state.resetDraft()
                state.settingsError = nil
                return .none

            case .saveSettingsButtonTapped:
                guard state.isSaveSettingsEnabled, let days = state.retentionDays else { return .none }
                state.settingsStatus = .saving
                state.settingsError = nil
                return .saveSettings(
                    filesClient,
                    serverURL: state.serverURL,
                    save: .init(
                        patch: SystemSettingsPatch(activity: ActivitySettings(
                            isEnabled: state.draft.isEnabled,
                            retentionDays: days
                        )),
                        section: \.activity,
                        missingMessage: "Settings response carried no activity.",
                        cancelLoad: CancelID.settings,
                        cancelSave: CancelID.save
                    ),
                    response: { .saveSettingsResponse($0) }
                )

            case let .saveSettingsResponse(.success(activity)):
                state.settingsStatus = .ready
                state.loadedSettings = activity
                state.isLogEnabled = activity.isEnabled
                state.resetDraft()
                return .merge(.send(.delegate(.saved)), loadPage(&state, more: false))

            case let .saveSettingsResponse(.failure(error)):
                state.settingsStatus = .ready
                state.settingsError = error.userMessage
                return .none

            case let .actionFilterChanged(action):
                state.filter.action = action
                return loadPage(&state, more: false)

            case let .outcomeFilterChanged(outcome):
                state.filter.outcome = outcome
                return loadPage(&state, more: false)

            case .filtersReset:
                state.filter = ActivityFilter(query: state.filter.query)
                return loadPage(&state, more: false)

            case let .queryChanged(query):
                state.filter.query = query
                let clock = clock
                return .run { send in
                    try await clock.sleep(for: FilesClient.searchDebounce)
                    await send(.searchSubmitted)
                }
                .cancellable(id: CancelID.query, cancelInFlight: true)

            case .searchSubmitted:
                return .merge(.cancel(id: CancelID.query), loadPage(&state, more: false))

            case .refreshButtonTapped:
                guard state.refreshPhase == .idle else { return .none }
                state.refreshPhase = .running
                return .merge(.cancel(id: CancelID.query), loadPage(&state, more: false))

            case .refreshSettled:
                state.refreshPhase = .idle
                return .none

            case .loadMoreButtonTapped:
                return loadPage(&state, more: true)

            case .clearButtonTapped:
                state.clearPhase.ask()
                return .none

            case .clearCancelled:
                state.clearPhase.cancel()
                return .none

            case .clearConfirmed:
                guard state.clearPhase != .running else { return .none }
                state.clearPhase = .running
                state.listError = nil
                let serverURL = state.serverURL
                let filesClient = filesClient
                return .api(
                    cancelID: CancelID.clear,
                    operation: {
                        try await filesClient.clearActivity(serverURL)
                        return true
                    },
                    response: { .clearResponse($0) }
                )

            case .clearResponse(.success):
                state.clearPhase = .idle
                return loadPage(&state, more: false)

            case let .clearResponse(.failure(error)):
                state.clearPhase = .idle
                state.listError = error.userMessage
                return .none

            case .delegate:
                return .none
            }
        }
    }
}
