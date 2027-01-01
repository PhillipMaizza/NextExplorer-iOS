#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import Dependencies
    import DesignSystem
    import Localization
    import SwiftUI

    private enum Metrics {
        static let shownVersions = 2
        static let rowSpacing: CGFloat = .space12
    }

    struct VersionsInfoSection: View {
        let item: FileItem
        let serverURL: URL
        let account: String
        let store: StoreOf<VersionsFeature>
        let onShowAll: () -> Void

        var body: some View {
            Group {
                if let history = store.state.history(for: item), history.rights.canSee {
                    VStack(alignment: .leading, spacing: Metrics.rowSpacing) {
                        DSFieldLabel(L10n.FileInfo.sectionVersions)
                            .accessibilityAddTraits(.isHeader)
                        if history.versions.isEmpty {
                            Text(L10n.FileInfo.versionsNone).type(.body3(.regular), style: .secondary)
                        } else {
                            ForEach(
                                Array(history.versions.prefix(Metrics.shownVersions + 1).enumerated()),
                                id: \.element.id
                            ) { index, version in
                                VersionRow(
                                    title: version.label ?? VersionFormat.date(version.modifiedAt),
                                    subtitle: version.rowSubtitle,
                                    badge: version.keptBadge
                                )
                                .opacity(index < Metrics.shownVersions ? 1 : .opacityHalf)
                            }
                            Button(L10n.Browse.actionShowAllVersions, action: onShowAll)
                                .type(.body3(.semibold), style: .link)
                        }
                    }
                    .transition(.opacity)
                }
            }
            .animation(DSMotion.stateFade, value: store.state.history(for: item))
            .task(id: item.id) {
                await store.send(.loadRequested(item: item, serverURL: serverURL, account: account)).finish()
            }
        }
    }

    #Preview("Folded, three versions") {
        let store = withDependencies {
            $0.filesClient.fetchVersions = { _, _ in
                FileVersionHistory(
                    isEnabled: true,
                    versions: (1 ... 3).map {
                        FileVersion(
                            id: "\($0)",
                            size: 46_000,
                            modifiedAt: .now.addingTimeInterval(-Double($0) * 86_400),
                            capturedAt: .now,
                            isPinned: $0 == 1
                        )
                    },
                    totalBytes: 138_000,
                    rights: .init(canSee: true, canDownload: true, canRestore: true, canRemove: true)
                )
            }
        } operation: {
            Store(initialState: VersionsFeature.State()) { VersionsFeature() }
        }
        VersionsInfoSection(
            item: browsePreviewItems[2],
            serverURL: URL(fileURLWithPath: "/"),
            account: "",
            store: store,
            onShowAll: {}
        )
        .padding(.space24)
    }
#endif
