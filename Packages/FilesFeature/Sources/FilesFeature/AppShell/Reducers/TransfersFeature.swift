import ComposableArchitecture
import CoreModels
import Foundation
import Localization

@Reducer
public struct TransfersFeature {
    public struct UploadToast: Equatable, Sendable {
        public var message: String
        public var openDestination: String?
    }

    enum OfflineRunReveal: Equatable, Sendable {
        case hidden, pending, shown
    }

    @ObservableState
    public struct State: Equatable {
        public var transferSheet: TransferQueue?
        var closedTransfers: Set<TransferQueue> = []
        var offlineRunReveal = OfflineRunReveal.hidden
        public var uploadToast: UploadToast?
        public var downloadToast: String?
        public var deviceExport = DeviceExportFeature.State()
        @Shared(.inMemory(OfflineDownloadProgress.sharedKey)) public var offlineProgress = OfflineDownloadProgress()
        #if os(macOS)
            public var lastSavedDownloadURL: URL?
        #endif

        public init() {}
    }

    public enum Action: Sendable {
        case transferSheetPresented(TransferQueue?)
        case transferToastClosed(TransferQueue)
        case transferToastShowAllButtonTapped(TransferQueue)
        case queueActivityChanged(TransferQueue)
        case queueEmptied(TransferQueue)
        case offlineRunChanged(isActive: Bool)
        case offlineRunRevealElapsed
        case uploadsFinished(UploadsFeature.FinishSummary, isDestinationVisible: Bool)
        case uploadToastOpenButtonTapped(String)
        case uploadToastDismissed
        case downloadsFinished(DownloadQueueFeature.FinishSummary)
        case downloadToastDismissed
        case openDownloadsTab
        case savedDownloadRevealButtonTapped
        case deviceExport(DeviceExportFeature.Action)
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case openFolder(String)
            case showDownloads
        }
    }

    @Dependency(\.continuousClock) var clock
    @Dependency(\.finder) var finder

    enum CancelID { case offlineRunReveal }

    static let offlineRevealDelay: Duration = .milliseconds(700)

    public init() {}

    public var body: some ReducerOf<Self> {
        Scope(state: \.deviceExport, action: \.deviceExport) {
            DeviceExportFeature()
        }
        Reduce { state, action in
            switch action {
            case let .transferSheetPresented(queue):
                state.transferSheet = queue
                return .none

            case let .transferToastClosed(queue):
                state.closedTransfers.insert(queue)
                return .none

            case let .transferToastShowAllButtonTapped(queue):
                state.closedTransfers.remove(queue)
                state.transferSheet = queue
                return .none

            case let .queueActivityChanged(queue):
                state.closedTransfers.remove(queue)
                return .none

            case let .queueEmptied(queue):
                if state.transferSheet == queue {
                    state.transferSheet = nil
                }
                return .none

            case let .offlineRunChanged(isActive):
                guard isActive else {
                    state.offlineRunReveal = .hidden
                    return .cancel(id: CancelID.offlineRunReveal)
                }
                state.offlineRunReveal = .pending
                let clock = clock
                return .run { send in
                    try await clock.sleep(for: Self.offlineRevealDelay)
                    await send(.offlineRunRevealElapsed)
                }
                .cancellable(id: CancelID.offlineRunReveal, cancelInFlight: true)

            case .offlineRunRevealElapsed:
                if state.offlineProgress.isActive {
                    state.offlineRunReveal = .shown
                }
                return .none

            case let .uploadsFinished(summary, isDestinationVisible):
                guard summary.failedCount == 0, summary.uploadedCount > 0 else { return .none }
                state.uploadToast = UploadToast(
                    message: summary.uploadedCount == 1
                        ? L10n.Uploads.complete
                        : L10n.Uploads.completeMany(summary.uploadedCount),
                    openDestination: isDestinationVisible ? nil : summary.lastDestination
                )
                return .none

            case let .uploadToastOpenButtonTapped(destination):
                state.uploadToast = nil
                return .send(.delegate(.openFolder(destination)))

            case .uploadToastDismissed:
                state.uploadToast = nil
                return .none

            case let .downloadsFinished(summary):
                #if os(macOS)
                    guard summary.failedCount == 0, summary.savedCount > 0 else { return .none }
                    if let savedURL = summary.lastSavedURL {
                        state.lastSavedDownloadURL = savedURL
                        state.downloadToast = Self.macSavedMessage(count: summary.savedCount, lastSavedURL: savedURL)
                    } else {
                        state.downloadToast = summary.savedCount == 1
                            ? L10n.DownloadQueue.savedOne
                            : L10n.DownloadQueue.savedMany(summary.savedCount)
                    }
                    return .none
                #else
                    return .send(.deviceExport(.queueFinished(summary)))
                #endif

            case .downloadToastDismissed:
                state.downloadToast = nil
                return .none

            case .openDownloadsTab:
                state.downloadToast = nil
                if state.transferSheet == .downloads {
                    state.transferSheet = nil
                }
                return .send(.delegate(.showDownloads))

            case .savedDownloadRevealButtonTapped:
                #if os(macOS)
                    guard let url = state.lastSavedDownloadURL else { return .none }
                    let finder = finder
                    return .run { _ in await finder.reveal(url) }
                #else
                    return .none
                #endif

            case let .deviceExport(.delegate(.confirmed(message))):
                state.downloadToast = message
                return .none

            case .deviceExport, .delegate:
                return .none
            }
        }
    }
}

#if os(macOS)
    extension TransfersFeature {
        static func macSavedMessage(count: Int, lastSavedURL: URL) -> String {
            let folderName = lastSavedURL.deletingLastPathComponent().lastPathComponent
            return count == 1
                ? L10n.Browse.downloadSavedTo(folderName)
                : L10n.Browse.downloadSavedAllTo(count, folderName)
        }
    }
#endif
