#if os(iOS)
    import AppStorageKeys
    import ComposableArchitecture
    import CoreModels
    import Dependencies
    import DesignSystem
    import FilesSupport
    import Localization
    import SwiftUI

    private enum Metrics {
        static let fullOpacityVersions = 1
        static let rowSpacing: CGFloat = .space12
    }

    struct VersionsInfoSection: View {
        @AppStorage(AppStorageKeys.dateDisplayFormat) private var dateFormatRaw = DateDisplayFormat.system.rawValue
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
                            let earlier = Array(history.versions.prefix(Metrics.fullOpacityVersions + 1))
                            VersionTimelineEntry(
                                isCurrent: true,
                                isLast: false,
                                line: .borderPrimary,
                                surface: .backgroundSecondary
                            ) {
                                VersionRow(
                                    title: VersionFormat.date(
                                        item.dateModified,
                                        format: DateDisplayFormat(rawValue: dateFormatRaw) ?? .system
                                    ),
                                    subtitle: FileSizeFormat.string(item.size),
                                    badge: L10n.FileInfo.versionCurrent,
                                    badgeTone: .amber
                                )
                            }
                            ForEach(Array(earlier.enumerated()), id: \.element.id) { index, version in
                                VersionTimelineEntry(
                                    isCurrent: false,
                                    isLast: index == earlier.count - 1,
                                    line: .borderPrimary,
                                    surface: .backgroundSecondary
                                ) {
                                    VersionRow(
                                        title: version.label ?? VersionFormat.date(
                                            version.modifiedAt,
                                            format: DateDisplayFormat(rawValue: dateFormatRaw) ?? .system
                                        ),
                                        subtitle: version.rowSubtitle,
                                        badge: version.keptBadge
                                    )
                                }
                                .opacity(index < Metrics.fullOpacityVersions ? 1 : .opacityHalf)
                            }
                            Button(L10n.Browse.actionShowAllVersions, action: onShowAll)
                                .type(.body3(.semibold), style: .link)
                        }
                    }
                    .dsCard()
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
