#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSupport
    import Localization
    import SwiftUI

    private enum Metrics {
        static let badgeHorizontalPadding: CGFloat = .space8
        static let badgeVerticalPadding: CGFloat = .space2
    }

    struct VersionRow: View {
        let title: String
        let subtitle: String
        var badge: String?

        var body: some View {
            VStack(alignment: .leading, spacing: .space2) {
                HStack(spacing: .space8) {
                    Text(title)
                        .type(.body2(.regular), style: .primaryOnSurface)
                        .lineLimit(1)
                    if let badge {
                        Text(badge)
                            .type(.caption(.semibold), style: .secondary)
                            .padding(.horizontal, Metrics.badgeHorizontalPadding)
                            .padding(.vertical, Metrics.badgeVerticalPadding)
                            .background(Capsule().fill(Color.secondaryDS.opacity(.opacityWash)))
                    }
                }
                Text(subtitle)
                    .type(.body3(.regular), style: .secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }

    struct VersionActions: View {
        let store: StoreOf<VersionsFeature>
        let rights: FileVersionHistory.Rights
        let version: FileVersion

        var body: some View {
            let isAvailable = version.isAvailable != false
            if rights.canRestore {
                Button(L10n.FileInfo.versionRestore) { store.send(.restoreButtonTapped(version)) }
                    .disabled(!isAvailable)
            }
            if rights.canDownload {
                Button(L10n.FileInfo.versionDownload) { store.send(.downloadButtonTapped(version)) }
                    .disabled(!isAvailable)
                Button(L10n.FileInfo.versionSaveCopy) { store.send(.saveCopyButtonTapped(version)) }
                    .disabled(!isAvailable)
            }
            if rights.canRestore {
                Divider()
                Button(L10n.FileInfo.versionRename) { store.send(.renameButtonTapped(version)) }
                Button(version.pinTitle) {
                    store.send(.pinToggled(version))
                }
            }
            if rights.canRemove {
                Divider()
                Button(L10n.FileInfo.versionDelete, role: .destructive) { store.send(.deleteButtonTapped(version)) }
            }
        }
    }

    @MainActor
    extension FileVersion {
        var rowTitle: String {
            label ?? modifiedAt.formatted(date: .omitted, time: .shortened)
        }

        var rowSubtitle: String {
            var parts: [String] = []
            if label != nil {
                parts.append(modifiedAt.formatted(date: .omitted, time: .shortened))
            }
            if let author = author?.label {
                parts.append(author)
            }
            parts.append(FileSizeFormat.string(size))
            return parts.joined(separator: InspectorMetrics.separator)
        }
    }

    struct VersionsDialogs: ViewModifier {
        let store: StoreOf<VersionsFeature>

        func body(content: Content) -> some View {
            content
                .dsAlert(isPresented: store.isPresenting(.restore)) { restoreAlert }
                .dsAlert(isPresented: store.isPresenting(.delete)) { deleteAlert }
                .dsSheet(item: store.presented(.rename, \.versionToRename)) { version in renameSheet(version) }
                .keptFilesShareSheet(store.sharedDownload) { store.send(.shareFinished) }
        }

        private var restoreAlert: DSAlertSheet {
            let version = store.versionToRestore
            return DSAlertSheet(
                icon: .restore,
                title: L10n.FileInfo.restoreTitle,
                message: version.map { L10n.FileInfo.restoreMessage(VersionFormat.date($0.modifiedAt)) },
                confirmTitle: L10n.FileInfo.restoreConfirm,
                onConfirm: {
                    if let version {
                        store.send(.restoreConfirmed(version))
                    }
                },
                onDismiss: { store.send(.dialogDismissed(.restore)) }
            )
        }

        private var deleteAlert: DSAlertSheet {
            let version = store.versionToDelete
            return DSAlertSheet(
                icon: .delete,
                title: L10n.FileInfo.deleteTitle,
                message: L10n.FileInfo.deleteMessage,
                confirmTitle: L10n.Common.delete,
                role: .destructive,
                onConfirm: {
                    if let version {
                        store.send(.deleteConfirmed(version))
                    }
                },
                onDismiss: { store.send(.dialogDismissed(.delete)) }
            )
        }

        private func renameSheet(_ version: FileVersion) -> some View {
            NameInputSheet(
                icon: IconKit.rename,
                title: L10n.FileInfo.renameTitle,
                placeholder: L10n.FileInfo.renamePlaceholder,
                confirmTitle: L10n.Common.save,
                initialName: store.renameDraft,
                isBusy: false,
                rule: .versionLabel,
                onConfirm: { name in
                    store.send(.renameConfirmed(version, label: name))
                },
                onCancel: { store.send(.dialogDismissed(.rename)) }
            )
        }
    }

    #Preview("Rows") {
        List {
            VersionRow(title: "09:12", subtitle: "48 KB", badge: L10n.FileInfo.versionCurrent)
            VersionRow(title: "Final draft", subtitle: "18:40 \u{00B7} 47 KB", badge: L10n.FileInfo.versionKept)
            VersionRow(title: "11:20", subtitle: "Phillip \u{00B7} 46 KB")
        }
    }
#endif
