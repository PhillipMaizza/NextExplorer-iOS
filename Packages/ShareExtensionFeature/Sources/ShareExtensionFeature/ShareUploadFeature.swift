import AuthClient
import ComposableArchitecture
import CoreModels
import FilesClient
import FolderPickerFeature
import Foundation
import Localization
import NetworkClient
import ShareUploads

/// The Share Extension's one screen: what is being uploaded, to which account and folder, and the
/// Upload button. With a default folder and "Upload Without Asking" set in the app's Settings it
/// starts on its own, so one tap on NextExplorer in the share sheet is all it takes.
@Reducer
public struct ShareUploadFeature {
    enum Constants {
        /// Long enough to read "Uploading in the background" before the sheet goes.
        static let closeDelay: Duration = .seconds(1.5)
        /// With VoiceOver or Switch Control running, long enough to hear the result and act on it.
        static let assistiveCloseDelay: Duration = .seconds(8)
        static let notFoundStatusCode = 404
    }

    public enum Phase: Hashable, Sendable {
        case loading
        /// Signed in; checking the server answers before anything can be uploaded.
        case checking
        case signedOut
        case locked
        /// The keychain holds a session this process could not read, which is not the same as
        /// being signed out: opening the app once usually repairs it.
        case sessionUnreadable
        case nothingToUpload
        case ready
        case preparing
        /// Everything is staged and being handed to the system. Closing no longer discards: the
        /// uploads may already be running.
        case handingOff
        /// Some files staged and some did not. The staged batch waits for the user to upload it or
        /// retry the others.
        case partiallyPrepared
        case started
        case failed
        /// The server wants a client certificate this device doesn't have for it, or refused the
        /// one presented. A background upload would retry that handshake for hours, so nothing
        /// is sent.
        case certificateRequired
        case certificateRejected
    }

    /// Something to tell the user next to the folder they are about to choose.
    public enum Notice: Equatable, Sendable {
        case defaultFolderUnavailable
    }

    @ObservableState
    public struct State: Equatable, Sendable {
        public var phase: Phase = .loading
        public var itemCount = 0
        /// How many of them are Live Photos, whose motion video goes along with the still.
        public var livePhotoCount = 0
        /// How many items the running preparation pass reads (a retry reads only the failures).
        public var preparingTotal = 0
        public var progress = PreparationProgress()
        /// How many files are staged and waiting, across every pass.
        public var stagedCount = 0
        /// How many of them are too big to send from here and wait for the app.
        public var deferredCount = 0
        /// The items the last pass could not prepare, by name.
        public var failures: [ItemFailure] = []
        public var notice: Notice?
        public var credentials: SessionCredentials?
        /// Every signed in account, to pick which one receives the files.
        public var accounts: [SessionCredentials] = []
        /// `""` until a folder is chosen: the server refuses uploads to the root.
        public var destination = ""
        /// Settings' "Upload Without Asking" for this account: uploads once the connection checks out.
        public var shouldUploadWithoutAsking = false
        /// Each shared item's name, editable before the upload starts.
        public var names: [EditableItemName] = []
        @Presents public var folderPicker: DestinationPickerFeature.State?

        public init() {}
    }

    public enum Action: Equatable {
        case onAppear
        case sessionLoaded(SessionCredentials?, UploadDefaults)
        case sessionUnreadable
        case accountsLoaded([SessionCredentials])
        case accountSelected(String)
        case connectionChecked(accountID: String, ConnectionCheck)
        case defaultFolderChecked(accountID: String, DefaultFolderCheck)
        case nameChanged(index: Int, String)
        case chooseFolderTapped
        case folderPicker(PresentationAction<DestinationPickerFeature.Action>)
        case uploadTapped
        case progressed(PreparationProgress)
        case preparationFinished(Result<PreparationReport, UploadFailure>)
        case uploadReadyTapped
        case uploadResponse(Result<Int, UploadFailure>)
        /// How many of the files are kept for the app instead of being sent; sent only when some are.
        case deferredCounted(Int)
        case retryTapped
        case openAppTapped
        case cancelTapped
        case viewDisappeared
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable {
            /// The extension should close; `completed` is whether anything was handed off.
            case close(completed: Bool)
        }
    }

    @Dependency(\.authClient) var authClient
    @Dependency(\.filesClient) var filesClient
    @Dependency(\.uploadDefaults) var uploadDefaults
    @Dependency(\.sharedItems) var sharedItems
    @Dependency(\.continuousClock) var clock
    @Dependency(\.cookieStorage) var cookieStorage
    @Dependency(\.openApp) var openApp
    @Dependency(\.shareAccessibility) var accessibility

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                guard state.phase == .loading else { return .none }
                state.itemCount = sharedItems.count()
                state.livePhotoCount = sharedItems.livePhotoCount()
                state.names = sharedItems.names().map(EditableItemName.init)
                guard state.itemCount > 0 else {
                    state.phase = .nothingToUpload
                    return .none
                }
                return loadSession()

            case let .accountsLoaded(accounts):
                state.accounts = accounts
                return .none

            case let .accountSelected(accountID):
                guard state.canChooseAccount, accountID != state.credentials?.accountID,
                      let credentials = state.accounts.first(where: { $0.accountID == accountID })
                else { return .none }
                let defaults = uploadDefaults.load(accountID)
                state.credentials = credentials
                state.destination = defaults.folderPath ?? ""
                state.notice = nil
                // Picking an account is a choice in itself: it never uploads on its own.
                state.shouldUploadWithoutAsking = false
                guard !credentials.isLocked else {
                    state.phase = .locked
                    return .cancel(id: CancelID.folder)
                }
                state.phase = .checking
                // This extension's own cookie jar only: the app's active account stays as it is.
                if let cookie = credentials.httpCookie {
                    cookieStorage.setCookie(cookie)
                }
                return .merge(.cancel(id: CancelID.folder), checkConnection(credentials))

            case let .sessionLoaded(credentials, defaults):
                guard let credentials else {
                    state.phase = .signedOut
                    return .none
                }
                state.credentials = credentials
                state.destination = defaults.folderPath ?? ""
                state.shouldUploadWithoutAsking = defaults.directFolder != nil
                guard !credentials.isLocked else {
                    state.phase = .locked
                    return announce(L10n.ShareUpload.locked)
                }
                state.phase = .checking
                return checkConnection(credentials)

            case .sessionUnreadable:
                state.phase = .sessionUnreadable
                return announce(L10n.ShareUpload.sessionUnreadable)

            case let .connectionChecked(accountID, check):
                guard state.phase == .checking, state.credentials?.accountID == accountID else { return .none }
                switch check {
                case .usable:
                    guard state.shouldUploadWithoutAsking, let credentials = state.credentials else {
                        state.phase = .ready
                        return .none
                    }
                    // Still checking: the folder has to be there before anything goes out.
                    return checkDefaultFolder(credentials, path: state.destination)
                case .signedOut:
                    state.phase = .signedOut
                case .certificateRequired:
                    state.phase = .certificateRequired
                case .certificateRejected:
                    state.phase = .certificateRejected
                }
                return .none

            case let .defaultFolderChecked(accountID, check):
                guard state.phase == .checking, state.credentials?.accountID == accountID else { return .none }
                switch check {
                case .usable:
                    state.phase = .ready
                    return .send(.uploadTapped)
                case .unavailable:
                    state.phase = .ready
                    state.destination = ""
                    state.shouldUploadWithoutAsking = false
                    state.notice = .defaultFolderUnavailable
                    guard let credentials = state.credentials else { return .none }
                    state.folderPicker = DestinationPickerFeature.State(
                        serverURL: credentials.serverBaseURL,
                        uploadStartingAt: ""
                    )
                    return announce(L10n.ShareUpload.defaultFolderUnavailable)
                case .signedOut:
                    state.phase = .signedOut
                    return .none
                }

            case let .nameChanged(index, text):
                guard state.canEditNames, state.names.indices.contains(index) else { return .none }
                state.names[index].text = text
                return .none

            case .chooseFolderTapped:
                guard let credentials = state.credentials, state.phase == .ready else { return .none }
                state.folderPicker = DestinationPickerFeature.State(
                    serverURL: credentials.serverBaseURL,
                    uploadStartingAt: state.destination
                )
                return .none

            case let .folderPicker(.presented(.delegate(.confirmed(destination)))):
                state.destination = destination
                state.notice = nil
                state.folderPicker = nil
                return .none

            case .folderPicker(.presented(.delegate(.cancelled))):
                state.folderPicker = nil
                return .none

            case .folderPicker:
                return .none

            case .uploadTapped:
                guard state.canUpload, let credentials = state.credentials else { return .none }
                state.notice = nil
                return prepare(&state, credentials: credentials, indexes: nil)

            case let .progressed(progress):
                guard state.phase == .preparing else { return .none }
                let isNewer = (progress.completed, progress.fraction) > (
                    state.progress.completed,
                    state.progress.fraction
                )
                if isNewer {
                    state.progress = progress
                }
                return .none

            case let .preparationFinished(.success(report)):
                guard state.phase == .preparing else { return .none }
                state.stagedCount = report.stagedCount
                state.failures = report.failures
                guard report.failures.isEmpty else {
                    state.phase = report.stagedCount > 0 ? .partiallyPrepared : .failed
                    return announce(L10n.ShareUpload.failedItemsHeader)
                }
                guard report.stagedCount > 0 else {
                    state.phase = .nothingToUpload
                    return discardBatch()
                }
                state.phase = .handingOff
                return startBatch()

            case .preparationFinished(.failure):
                guard state.phase == .preparing else { return .none }
                state.phase = .failed
                state.failures = []
                return .merge(discardBatch(), announce(L10n.ShareUpload.failed))

            case .uploadReadyTapped:
                guard state.phase == .partiallyPrepared else { return .none }
                // The hand off is quick but not instant: no second tap may start it twice.
                state.phase = .handingOff
                state.progress = PreparationProgress(completed: state.preparingTotal)
                return startBatch()

            case let .deferredCounted(count):
                state.deferredCount = count
                return .none

            case .uploadResponse where state.phase != .handingOff:
                return .none

            case .uploadResponse(.success(0)):
                state.phase = .nothingToUpload
                return .none

            case .uploadResponse(.success):
                state.phase = .started
                let isAssistive = accessibility.isAssistiveTechnologyRunning()
                let delay = isAssistive ? Constants.assistiveCloseDelay : Constants.closeDelay
                let clock = clock
                return .merge(
                    announce(state.startedMessage),
                    .run { send in
                        try await clock.sleep(for: delay)
                        await send(.delegate(.close(completed: true)))
                    }
                    .cancellable(id: CancelID.close, cancelInFlight: true)
                )

            case .uploadResponse(.failure):
                state.phase = .failed
                state.failures = []
                return announce(L10n.ShareUpload.failed)

            case .retryTapped:
                switch state.phase {
                case .signedOut, .locked, .sessionUnreadable:
                    state.phase = .loading
                    state.credentials = nil
                    state.accounts = []
                    return loadSession()
                case .certificateRequired, .certificateRejected:
                    guard let credentials = state.credentials else { return .none }
                    state.phase = .checking
                    return checkConnection(credentials)
                case .failed, .partiallyPrepared:
                    guard let credentials = state.credentials else { return .none }
                    let indexes = state.failures.isEmpty ? nil : state.failures.map(\.index)
                    // Without named failures the whole pass failed: start over on a clean batch, once
                    // the old one is gone.
                    return .concatenate(
                        indexes == nil ? discardBatch() : .none,
                        prepare(&state, credentials: credentials, indexes: indexes)
                    )
                case .loading, .checking, .nothingToUpload, .ready, .preparing, .handingOff, .started:
                    return .none
                }

            case .openAppTapped:
                let openApp = openApp
                return .run { _ in openApp.open() }

            case .cancelTapped:
                // The hand off finishes within moments and the sheet closes itself after it: a
                // close now would race the start and could cut it short.
                guard state.phase != .handingOff else { return .none }
                // Once started the uploads belong to the system: closing never stops them.
                return .merge(
                    .cancel(id: CancelID.upload),
                    .cancel(id: CancelID.close),
                    state.hasStagedFiles ? discardBatch() : .none,
                    .send(.delegate(.close(completed: state.phase == .started)))
                )

            case .viewDisappeared:
                guard state.hasStagedFiles else { return .cancel(id: CancelID.close) }
                return .merge(.cancel(id: CancelID.upload), .cancel(id: CancelID.close), discardBatch())

            case .delegate:
                return .none
            }
        }
        .ifLet(\.$folderPicker, action: \.folderPicker) {
            DestinationPickerFeature()
        }
    }
}

extension ShareUploadFeature.State {
    /// A batch may be staged on disk that nothing has started yet.
    var hasStagedFiles: Bool {
        [.preparing, .partiallyPrepared, .failed].contains(phase)
    }
}
