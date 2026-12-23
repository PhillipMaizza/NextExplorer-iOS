import ComposableArchitecture
import Dependencies
import DesignSystem
import Localization
import SwiftUI

private enum Constants {
    static let sectionSpacing: CGFloat = .space12
    static let progressSpacing: CGFloat = .space8
    static let failureLineLimit = 3
}

extension ItemFailureCause {
    var message: String {
        switch self {
        case .cannotRead: L10n.ShareUpload.causeCannotRead
        case .notEnoughSpace: L10n.ShareUpload.causeNotEnoughSpace
        case .folder: L10n.ShareUpload.causeFolder
        case .other: L10n.ShareUpload.causeUnknown
        }
    }
}

extension ItemFailure {
    /// "IMG_0042.MOV: It couldn't be read."
    var line: String {
        L10n.ShareUpload.failedItemLine(name, cause.message)
    }
}

/// The line under the title (iPhone and iPad): how many files, the progress while preparing, or
/// why nothing can be uploaded and what to do about it.
struct ShareUploadStatus: View {
    let store: StoreOf<ShareUploadFeature>

    var body: some View {
        VStack(alignment: .leading, spacing: Constants.sectionSpacing) {
            switch store.phase {
            case .loading:
                DSSpinner().frame(maxWidth: .infinity)
            case .signedOut, .locked, .sessionUnreadable, .nothingToUpload:
                problemNote
            case .failed:
                if store.failures.isEmpty {
                    problemNote
                }
                ShareUploadFailureList(failures: store.failures)
            case .partiallyPrepared:
                Text(L10n.ShareUpload.readyCount(store.stagedCount, store.preparingTotal)).type(.body2(.semibold))
                ShareUploadFailureList(failures: store.failures)
            case .certificateRequired, .certificateRejected, .serverRefused:
                problemNote
            case .checking:
                Text(L10n.Browse.fileCount(store.itemCount)).type(.body2(.regular), style: .secondary)
                livePhotoNote
                HStack(spacing: Constants.progressSpacing) {
                    DSSpinner(size: .tiny).accessibilityHidden(true)
                    Text(L10n.ShareUpload.checking(store.serverName)).type(.body3(.regular), style: .secondary)
                }
            case .ready:
                Text(L10n.Browse.fileCount(store.itemCount)).type(.body2(.regular), style: .secondary)
                livePhotoNote
                if let message = store.unreachableMessage {
                    DSNote(message, kind: .warning)
                }
                if store.entry == .defaultFolderUnavailable {
                    DSNote(L10n.ShareUpload.defaultFolderUnavailable, kind: .warning)
                }
            case .preparing, .handingOff:
                VStack(alignment: .leading, spacing: Constants.progressSpacing) {
                    DSProgressBar(value: store.preparationFraction)
                    HStack {
                        Text(L10n.Offline.preparing)
                        Spacer()
                        Text(L10n.ShareUpload.preparingCount(store.preparingStep, store.preparingTotal))
                    }
                    .type(.body3(.regular), style: .secondary)
                    DSNote(L10n.ShareUpload.keepOpen, kind: .info)
                }
                .accessibilityElement(children: .combine)
            case .started:
                ShareUploadStartedCard(message: store.startedMessage)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private extension ShareUploadStatus {
    @ViewBuilder
    var problemNote: some View {
        if let message = store.phase.problemNoteText {
            DSNote(message, kind: .error)
        }
    }

    @ViewBuilder
    var livePhotoNote: some View {
        if store.livePhotoCount > 0 {
            Text(L10n.ShareUpload.livePhotoNote).type(.body3(.regular), style: .secondary)
        }
    }
}

struct ShareUploadStartedCard: View {
    let message: String

    var body: some View {
        EmptyCard(
            icons: EmptyCardIcons(
                leading: [IconKit.photo, IconKit.document],
                highlighted: IconKit.checkmarkCircleFill,
                trailing: [IconKit.film, IconKit.music]
            ),
            title: L10n.ShareUpload.startedTitle,
            message: message
        )
        .frame(maxWidth: .infinity)
    }
}

struct ShareUploadFailureList: View {
    let failures: [ItemFailure]

    var body: some View {
        if !failures.isEmpty {
            VStack(alignment: .leading, spacing: .space8) {
                Text(L10n.ShareUpload.failedItemsHeader).type(.body3(.semibold))
                LazyVStack(alignment: .leading, spacing: .space4) {
                    ForEach(failures) { failure in
                        Text(failure.line)
                            .type(.body3(.regular), style: .secondary)
                            .lineLimit(Constants.failureLineLimit)
                            .truncationMode(.middle)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .dsCard()
            .accessibilityElement(children: .contain)
        }
    }
}

extension ShareUploadFeature.Control {
    var title: String {
        switch self {
        case .upload: L10n.ShareUpload.upload
        case .uploadReady: L10n.ShareUpload.uploadReady
        case .retryFailed: L10n.ShareUpload.retryFailed
        case .retry: L10n.Common.retry
        case .openApp: L10n.ShareUpload.openApp
        }
    }
}

/// The buttons under the status (iPhone and iPad), read from the same mapping the Mac sheet uses.
/// A state only the app can fix shows its instruction and no button: the extension cannot be
/// repaired before it closes.
struct ShareUploadActions: View {
    let store: StoreOf<ShareUploadFeature>

    var body: some View {
        VStack(spacing: .space8) {
            if let confirmControl = store.confirmControl {
                Button(confirmControl.title) {
                    store.send(confirmControl.action)
                }
                .buttonStyle(.ds(.primary, width: .full, isLoading: store.isWorking))
                .disabled(!store.isConfirmControlEnabled)
            }
            if store.phase == .started {
                Button(L10n.Common.done) { store.send(.cancelButtonTapped) }
                    .buttonStyle(.ds(.primary, width: .full))
            }
            if let retryControl = store.retryControl {
                Button(retryControl.title) { store.send(retryControl.action) }
                    .buttonStyle(.ds(.secondary, width: .full))
            }
        }
    }
}

#Preview("Status, every phase") {
    ScrollView {
        VStack(alignment: .leading, spacing: .space16) {
            ForEach(ShareUploadFeature.Phase.previewCases, id: \.self) { phase in
                ShareUploadStatus(store: .preview(phase))
            }
        }
        .padding(.space24)
    }
}

#Preview("Status, with Live Photos") {
    ShareUploadStatus(store: .preview(.ready, livePhotos: 3))
        .padding(.space24)
}

#Preview("Status, default folder gone") {
    ShareUploadStatus(store: .preview(.ready, entry: .defaultFolderUnavailable))
        .padding(.space24)
}

#Preview("Failed items") {
    ShareUploadStatus(store: .preview(.partiallyPrepared, failures: ItemFailure.previews))
        .padding(.space24)
}

#Preview("Failure list") {
    ShareUploadFailureList(failures: ItemFailure.previews)
        .padding(.space24)
}

#Preview("Actions") {
    VStack(spacing: .space24) {
        ForEach(
            [ShareUploadFeature.Phase.ready, .checking, .partiallyPrepared, .failed, .signedOut],
            id: \.self
        ) { phase in
            ShareUploadActions(store: .preview(phase))
        }
    }
    .padding(.space24)
}

extension ShareUploadFeature.Phase {
    static let previewCases: [ShareUploadFeature.Phase] = [
        .loading, .checking, .ready, .preparing, .handingOff, .partiallyPrepared, .started, .signedOut, .locked,
        .sessionUnreadable,
        .nothingToUpload, .failed, .certificateRequired, .certificateRejected,
        .serverRefused(.changed),
    ]
}

extension ItemFailure {
    static let previews = [
        ItemFailure(index: 1, name: "IMG_0042.MOV", cause: .notEnoughSpace),
        ItemFailure(
            index: 4,
            name: "Quarterly report with a very long file name that keeps going.pdf",
            cause: .cannotRead
        ),
        ItemFailure(index: 7, name: "File 8", cause: .other),
    ]
}
