#if os(iOS)
    import AppStorageKeys
    import ComposableArchitecture
    import CoreModels
    import Dependencies
    import DesignSystem
    import FilesClient
    import FilesPreview
    import FilesSupport
    import Localization
    import SwiftUI

    struct VersionsPage: View {
        let item: FileItem
        let serverURL: URL
        let account: String
        let store: StoreOf<VersionsFeature>

        @Environment(\.screen) private var screen
        @AppStorage(AppStorageKeys.dateDisplayFormat) private var dateFormatRaw = DateDisplayFormat.system.rawValue

        private var dateFormat: DateDisplayFormat {
            DateDisplayFormat(rawValue: dateFormatRaw) ?? .system
        }

        private var pageFill: Color {
            screen.usesPadDesign ? .backgroundSecondary : .backgroundPrimary
        }

        private var rowFill: Color {
            screen.usesPadDesign ? .regularRow : .backgroundSecondary
        }

        var body: some View {
            content
                .background(pageFill)
                .navigationTitle(L10n.FileInfo.sectionVersions)
                .navigationBarTitleDisplayMode(.inline)
                .modifier(VersionsDialogs(store: store))
                .dsToast(.presented(notice) { store.send(.noticeDismissed) })
                .fullScreenCover(item: .presented(store.viewedVersion) { store.send(.viewedVersionClosed) }) {
                    viewedPage($0)
                }
                .task(id: item.id) { await store.send(loadRequest).finish() }
        }

        private var notice: DSToastMessage? {
            store.notice.map { notice in
                switch notice.kind {
                case .success: .success(notice.message, id: String(notice.serial))
                case .failure: .failure(message: notice.message, id: String(notice.serial))
                }
            }
        }

        private func viewedPage(_ viewed: ViewedVersion) -> some View {
            FilePreviewContainerView(fileURL: viewed.url, errorMessage: nil) { store.send(.viewedVersionClosed) }
                .safeAreaInset(edge: .bottom, spacing: .zero) {
                    if store.state.history(for: item)?.rights.canRestore == true {
                        DSSheetFooter {
                            Button(L10n.FileInfo.restoreConfirm) { store.send(.viewedVersionRestoreTapped) }
                                .buttonStyle(.ds(.primary, width: .full))
                        }
                        .dsBottomBarBackground()
                    }
                }
        }

        @ViewBuilder
        private var content: some View {
            if let history = store.state.history(for: item) {
                if history.rights.canSee {
                    list(history)
                } else {
                    EmptyGuide(title: L10n.FileInfo.versionsNone) {
                        EmptyGuideTile(icon: IconKit.versions)
                    } detail: {
                        GuideBody(L10n.FileInfo.versionsNoneHint)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else if store.failedLoads.contains(item.id) {
                EmptyStateView(icon: IconKit.error, message: L10n.FileInfo.versionsLoadFailed) {
                    store.send(loadRequest)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                list(Self.placeholder)
                    .skeletonPage()
            }
        }

        private func list(_ history: FileVersionHistory) -> some View {
            List {
                Section {
                    VersionRow(
                        title: VersionFormat.date(item.dateModified, format: dateFormat),
                        subtitle: FileSizeFormat.string(item.size),
                        badge: L10n.FileInfo.versionCurrent,
                        badgeTone: .amber
                    )
                    .glowsWhenRedacted()
                    .listRowBackground(rowFill)
                } header: {
                    DSFieldLabel(item.name).listTitleEdge()
                } footer: {
                    if history.versions.isEmpty {
                        Text(L10n.FileInfo.versionsNone)
                            .type(.body3(.regular), style: .secondary)
                            .listFooterEdge()
                    }
                }
                ForEach(Self.days(history.versions), id: \.day) { group in
                    Section {
                        ForEach(group.versions) { version in
                            row(version, rights: history.rights)
                                .listRowBackground(rowFill)
                        }
                    } header: {
                        DSFieldLabel(dateFormat.string(from: group.day)).listTitleEdge()
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .refreshable { await store.send(loadRequest).finish() }
        }

        private func row(_ version: FileVersion, rights: FileVersionHistory.Rights) -> some View {
            HStack(spacing: .space8) {
                Button { store.send(.versionTapped(version)) } label: {
                    HStack(spacing: .space8) {
                        VersionRow(
                            title: version.rowTitle,
                            subtitle: version.rowSubtitle,
                            badge: version.keptBadge
                        )
                        .glowsWhenRedacted()
                        if store.openingVersionID == version.id {
                            DSSpinner().controlSize(.small)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(DSPressableButtonStyle())
                .disabled(!rights.canDownload || version.isAvailable == false)
                if rights.hasVersionActions {
                    Menu {
                        VersionActions(store: store, rights: rights, version: version)
                    } label: {
                        IconKit.ellipsis
                            .foregroundStyle(Color.secondaryDS)
                            .frame(width: .size44, height: .size44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel(L10n.FileInfo.versionActions)
                }
            }
            .contextMenu {
                VersionActions(store: store, rights: rights, version: version)
            }
            .swipeActions(edge: .trailing) {
                if rights.canRestore, version.isAvailable != false {
                    Button(L10n.FileInfo.restoreConfirm) { store.send(.restoreButtonTapped(version)) }
                        .tint(Color.accent)
                }
            }
        }

        private var loadRequest: VersionsFeature.Action {
            .loadRequested(item: item, serverURL: serverURL, account: account)
        }

        private static let placeholder = FileVersionHistory(
            isEnabled: true,
            versions: (0 ..< 4).map {
                FileVersion(id: String($0), size: .zero, modifiedAt: .distantPast, capturedAt: .distantPast)
            },
            totalBytes: .zero,
            rights: .init(canSee: true, canDownload: true, canRestore: true, canRemove: true)
        )

        static func days(_ versions: [FileVersion]) -> [(day: Date, versions: [FileVersion])] {
            let calendar = Calendar.current
            return Dictionary(grouping: versions) { calendar.startOfDay(for: $0.modifiedAt) }
                .map { (day: $0.key, versions: $0.value.sorted { $0.modifiedAt > $1.modifiedAt }) }
                .sorted { $0.day > $1.day }
        }
    }

    @MainActor
    private func versionsPreview(_ history: FileVersionHistory?) -> some View {
        let store = withDependencies {
            $0.filesClient.fetchVersions = { _, _ in
                guard let history else { throw FilesClientError.offline }
                return history
            }
        } operation: {
            Store(initialState: VersionsFeature.State()) { VersionsFeature() }
        }
        return NavigationStack {
            VersionsPage(
                item: browsePreviewItems[2],
                serverURL: URL(fileURLWithPath: "/"),
                account: "",
                store: store
            )
        }
    }

    private let previewHistory = FileVersionHistory(
        isEnabled: true,
        versions: [
            FileVersion(
                id: "1",
                size: 47_000,
                modifiedAt: .now.addingTimeInterval(-3_600),
                capturedAt: .now,
                label: "Final draft",
                isPinned: true
            ),
            FileVersion(id: "2", size: 46_000, modifiedAt: .now.addingTimeInterval(-90_000), capturedAt: .now),
            FileVersion(id: "3", size: 45_000, modifiedAt: .now.addingTimeInterval(-260_000), capturedAt: .now),
        ],
        totalBytes: 138_000,
        rights: .init(canSee: true, canDownload: true, canRestore: true, canRemove: true)
    )

    #Preview("Versions") {
        versionsPreview(previewHistory)
    }

    #Preview("Failed, dark") {
        versionsPreview(nil)
            .preferredColorScheme(.dark)
    }
#endif
