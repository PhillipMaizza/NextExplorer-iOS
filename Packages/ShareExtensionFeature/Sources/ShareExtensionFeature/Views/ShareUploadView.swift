import AuthClient
import ComposableArchitecture
import CoreModels
import Dependencies
import DesignSystem
import FolderPickerFeature
import Localization
import SampleData
import SwiftUI

private enum Metrics {
    static let contentSpacing: CGFloat = .space24
    static let sectionSpacing: CGFloat = .space8
    static let padding: CGFloat = .space24
    static let singleLine = 1
}

/// The Share Extension's screen. A design system card on iPhone and iPad, a native form on the Mac.
public struct ShareUploadView: View {
    @Bindable var store: StoreOf<ShareUploadFeature>

    public init(store: StoreOf<ShareUploadFeature>) {
        self.store = store
    }

    public var body: some View {
        content
            .onAppear { store.send(.onAppear) }
            .sheet(item: $store.scope(state: \.folderPicker, action: \.folderPicker)) { pickerStore in
                DestinationPickerView(store: pickerStore)
            }
    }

    private var content: some View {
        #if os(macOS)
            ShareUploadMacView(store: store)
        #else
            phoneBody
        #endif
    }

    private var phoneBody: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: Metrics.contentSpacing) {
                    DSSheetHeader(
                        icon: IconKit.upload,
                        title: L10n.ShareUpload.title,
                        closeAccessibilityLabel: L10n.Common.close,
                        onClose: { store.send(.cancelButtonTapped) }
                    )
                    ShareUploadStatus(store: store)
                    if store.phase == .started, !Device.isPhone {
                        ShareUploadActions(store: store)
                    }
                    if store.shouldShowNames {
                        ShareUploadSection(title: store.namesTitle) {
                            ShareUploadNameFields(store: store)
                        }
                    }
                    if store.showsAccountSection, store.phase != .started {
                        ShareUploadSection(title: L10n.ShareUpload.accountLabel) {
                            ShareUploadAccountMenu(store: store)
                        }
                    }
                    if store.showsFolderSection, store.phase != .started {
                        ShareUploadSection(title: L10n.ShareUpload.folderLabel) {
                            ShareUploadFolderButton(store: store)
                        }
                    }
                }
                .padding(Metrics.padding)
            }
            if store.hasActions || (store.phase == .started && Device.isPhone) {
                DSSheetFooter {
                    ShareUploadActions(store: store)
                }
            }
        }
        .background(Color.backgroundPrimary)
    }
}

struct ShareUploadSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Metrics.sectionSpacing) {
            DSFieldLabel(title)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ShareUploadPlaceholder: View {
    let store: StoreOf<ShareUploadFeature>

    var body: some View {
        VStack(alignment: .leading, spacing: Metrics.contentSpacing) {
            Text(L10n.Browse.fileCount(1)).type(.body2(.regular), style: .secondary)
            ShareUploadSection(title: L10n.ShareUpload.accountLabel) {
                ShareUploadAccountRow(name: L10n.ShareUpload.accountLabel, server: L10n.ShareUpload.title)
            }
            ShareUploadSection(title: L10n.ShareUpload.folderLabel) {
                ShareUploadFolderButton(store: store)
            }
        }
        .redacted(reason: .placeholder)
        .shimmering()
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.Common.loading)
    }
}

/// The account receiving the files: a menu of every signed in account when there are several.
struct ShareUploadAccountMenu: View {
    let store: StoreOf<ShareUploadFeature>

    var body: some View {
        if store.canChooseAccount {
            Menu {
                Picker(L10n.ShareUpload.accountLabel, selection: Binding(
                    get: { store.credentials?.accountID ?? "" },
                    set: { store.send(.accountSelected($0)) }
                )) {
                    // Title and subtitle lines: a long server name no longer breaks mid word.
                    ForEach(store.accounts, id: \.accountID) { account in
                        VStack {
                            Text(account.username ?? account.serverBaseURL.host() ?? "")
                            Text(account.serverBaseURL.host() ?? "")
                        }
                        .tag(account.accountID)
                    }
                }
                .pickerStyle(.inline)
            } label: {
                ShareUploadAccountRow(name: store.accountDisplayName, server: store.serverName) {
                    IconKit.chevronUpDown.foregroundStyle(Color.secondaryDS)
                }
            }
            .buttonStyle(DSPressableButtonStyle())
            .accessibilityLabel(L10n.ShareUpload.accountLabel)
            .accessibilityValue(store.accountName)
            .accessibilityHint(L10n.ShareUpload.accountHint)
        } else {
            ShareUploadAccountRow(name: store.accountDisplayName, server: store.serverName)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(L10n.ShareUpload.accountLabel)
                .accessibilityValue(store.accountName)
        }
    }
}

struct ShareUploadAccountRow<Accessory: View>: View {
    let name: String
    let server: String
    @ViewBuilder var accessory: Accessory

    var body: some View {
        HStack(spacing: .space12) {
            AvatarView.person(name, size: .size40)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: .space2) {
                Text(name).type(.body2(.semibold), style: .primaryOnSurface)
                if server != name {
                    Text(server).type(.body3(.regular), style: .secondary)
                }
            }
            .lineLimit(Metrics.singleLine)
            .truncationMode(.middle)
            Spacer()
            accessory
        }
        .dsCard()
    }
}

extension ShareUploadAccountRow where Accessory == EmptyView {
    init(name: String, server: String) {
        self.init(name: name, server: server) { EmptyView() }
    }
}

#Preview("Account row") {
    VStack {
        ShareUploadAccountRow(name: SampleName.janeDoe, server: SampleServer.url.serverHost)
        ShareUploadAccountRow(name: SampleName.janeDoe, server: SampleServer.url.serverHost) {
            IconKit.chevronUpDown
        }
    }
}

struct ShareUploadFolderButton: View {
    let store: StoreOf<ShareUploadFeature>

    var body: some View {
        Button {
            store.send(.chooseFolderButtonTapped)
        } label: {
            HStack(spacing: .space8) {
                IconKit.folder.foregroundStyle(Color.secondaryDS)
                Text(store.destinationLabel)
                    .type(.body2(.regular), style: store.destinationStyle)
                    .lineLimit(Metrics.singleLine)
                    .truncationMode(.head)
                Spacer()
                if store.phase == .ready {
                    DSChevron()
                }
            }
            .dsCard()
        }
        .buttonStyle(DSPressableButtonStyle())
        .disabled(store.phase != .ready)
        .accessibilityLabel(L10n.ShareUpload.folderLabel)
        .accessibilityValue(store.destinationLabel)
        .accessibilityHint(L10n.ShareUpload.folderHint)
    }
}

extension StoreOf<ShareUploadFeature> {
    static func preview(
        _ phase: ShareUploadFeature.Phase,
        destination: String = "Photos/2026",
        accounts: Int = 1,
        entry: ShareUploadFeature.Entry = .ask,
        failures: [ItemFailure] = [],
        livePhotos: Int = 0,
        names: [String] = [],
        deferredCount: Int = 0
    ) -> StoreOf<ShareUploadFeature> {
        var state = ShareUploadFeature.State()
        state.accounts = Array([SessionCredentials.preview, .previewSecond].prefix(accounts))
        state.phase = phase
        state.itemCount = 12
        state.livePhotoCount = livePhotos
        state.preparingTotal = 12
        state.progress = PreparationProgress(completed: 4, fraction: 0.4)
        state.stagedCount = 9
        state.deferredCount = deferredCount
        state
            .failures = phase == .failed || phase == .partiallyPrepared
            ? (failures.isEmpty ? ItemFailure.previews : failures)
            : []
        state.entry = entry
        state.destination = destination
        state.names = names.map { EditableItemName(SharedItemName(base: $0)) }
        if phase != .signedOut, phase != .sessionUnreadable {
            state.credentials = .preview
        }
        return Store(initialState: state) { EmptyReducer() }
    }
}

private enum PreviewConstants {
    static let firstHost = SampleServer.filesHost
    static let secondHost = "home.example.org"
    static let cookieName = AuthClientConfiguration.CookieName.local
    static let cookieValue = "preview"
    static let cookiePath = "/"
}

extension SessionCredentials {
    private static func previewAccount(host: String, username: String) -> SessionCredentials {
        SessionCredentials(
            serverBaseURL: URL(string: "https://\(host)") ?? URL(fileURLWithPath: PreviewConstants.cookiePath),
            authMode: .local,
            cookieName: PreviewConstants.cookieName,
            cookieValue: PreviewConstants.cookieValue,
            cookieDomain: host,
            cookiePath: PreviewConstants.cookiePath,
            isCookieSecure: true,
            expiresAt: nil,
            username: username
        )
    }

    static let previewSecond = previewAccount(host: PreviewConstants.secondHost, username: "family")
    static let preview = previewAccount(host: PreviewConstants.firstHost, username: "phillip")
}

#Preview("Ready") { ShareUploadView(store: .preview(.ready)) }
#Preview("Ready, one file to name") { ShareUploadView(store: .preview(.ready, names: ["IMG_0042"])) }
#Preview("Two accounts") { ShareUploadView(store: .preview(.ready, accounts: 2)) }
#Preview("No folder yet") { ShareUploadView(store: .preview(.ready, destination: "")) }
#Preview("Preparing") { ShareUploadView(store: .preview(.preparing)) }
#Preview("Handing off") { ShareUploadView(store: .preview(.handingOff)) }
#Preview("Started") { ShareUploadView(store: .preview(.started)) }
#Preview("Started, big files kept for the app") {
    ShareUploadView(store: .preview(.started, deferredCount: 2))
}

#Preview("Loading") { ShareUploadView(store: .preview(.loading)) }
#Preview("Checking the server") { ShareUploadView(store: .preview(.checking)) }
#Preview("Partly prepared") { ShareUploadView(store: .preview(.partiallyPrepared)) }
#Preview("Signed out") { ShareUploadView(store: .preview(.signedOut)) }
#Preview("Locked") { ShareUploadView(store: .preview(.locked)) }
#Preview("Session unreadable") { ShareUploadView(store: .preview(.sessionUnreadable)) }
#Preview("Nothing to upload") { ShareUploadView(store: .preview(.nothingToUpload)) }
#Preview("Failed") { ShareUploadView(store: .preview(.failed)) }
#Preview("Certificate required") { ShareUploadView(store: .preview(.certificateRequired)) }
#Preview("Certificate refused") { ShareUploadView(store: .preview(.certificateRejected)) }
#Preview("Default folder gone") { ShareUploadView(store: .preview(
    .ready,
    destination: "",
    entry: .defaultFolderUnavailable
)) }

#Preview("Account menu") {
    VStack(spacing: .space16) {
        ShareUploadAccountMenu(store: .preview(.ready, accounts: 2))
        ShareUploadAccountMenu(store: .preview(.ready))
    }
    .padding(.space24)
}

#Preview("Folder button") {
    VStack(spacing: .space16) {
        ShareUploadFolderButton(store: .preview(.ready))
        ShareUploadFolderButton(store: .preview(.ready, destination: ""))
        ShareUploadFolderButton(store: .preview(.preparing))
    }
    .padding(.space24)
}
