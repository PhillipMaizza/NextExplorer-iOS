#if os(macOS)
    import AppKit
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    private enum Constants {
        static let listedVersions = 5
    }

    struct MacVersionsMenu<MenuLabel: View>: View {
        let phase: VersionsMenuPhase
        let canSaveCopy: Bool
        let downloadName: (FileVersion) -> String?
        let onShowAll: () -> Void
        let onRestore: (FileVersion) -> Void
        let onSaveCopy: (FileVersion) -> Void
        let onDownload: (FileVersion, URL) -> Void
        @ViewBuilder let label: () -> MenuLabel
        var onPick: () -> Void = {}

        var body: some View {
            if phase != .hidden {
                MacSubmenu {
                    entries(phase)
                } label: {
                    label()
                }
            }
        }

        @ViewBuilder
        func entries(_ phase: VersionsMenuPhase) -> some View {
            switch phase {
            case .hidden, .unloaded:
                EmptyView()
            case .loading:
                Button(L10n.Common.loading) {}
                    .disabled(true)
            case let .loaded(history):
                if history.versions.isEmpty {
                    Button(L10n.FileInfo.versionsNone) {}
                        .disabled(true)
                }
                ForEach(history.versions.prefix(Constants.listedVersions)) { version in
                    versionEntry(version, history: history)
                }
            }
            if phase != .unloaded {
                Divider()
            }
            Button(L10n.Browse.actionShowAllVersions) {
                onPick()
                onShowAll()
            }
        }

        @ViewBuilder
        private func versionEntry(
            _ version: FileVersion,
            history: FileVersionHistory
        ) -> some View {
            let title = version.label ?? VersionFormat.date(version.modifiedAt)
            if version.isAvailable != false, history.rights.canActOnVersion {
                MacSubmenu(title) {
                    if history.rights.canRestore {
                        Button(L10n.FileInfo.versionRestore) {
                            onPick(); onRestore(version)
                        }
                    }
                    if history.rights.canDownload {
                        Button(L10n.FileInfo.versionDownload) { onPick(); download(version) }
                        if canSaveCopy {
                            Button(L10n.FileInfo.versionSaveCopy) {
                                onPick()
                                onSaveCopy(version)
                            }
                        }
                    }
                }
            } else {
                Button(title) {}
                    .disabled(true)
            }
        }
    }

    private extension MacVersionsMenu {
        func download(_ version: FileVersion) {
            guard let name = downloadName(version) else { return }
            let panel = NSSavePanel()
            panel.nameFieldStringValue = name
            guard panel.runModal() == .OK, let destination = panel.url else { return }
            onDownload(version, destination)
        }
    }

    private extension FileVersionHistory.Rights {
        var canActOnVersion: Bool {
            canRestore || canDownload
        }
    }

    #Preview("Versions menu") {
        let history = FileVersionHistory(
            isEnabled: true,
            versions: [
                FileVersion(
                    id: "1", size: 47_000, modifiedAt: .now.addingTimeInterval(-3_600), capturedAt: .now,
                    label: "Final draft", isPinned: true
                ),
                FileVersion(id: "2", size: 46_000, modifiedAt: .now.addingTimeInterval(-90_000), capturedAt: .now),
            ],
            totalBytes: 93_000,
            rights: .init(canSee: true, canDownload: true, canRestore: true, canRemove: true)
        )
        MacVersionsMenu(
            phase: .loaded(history),
            canSaveCopy: true,
            downloadName: { _ in "Report.pdf" },
            onShowAll: {},
            onRestore: { _ in },
            onSaveCopy: { _ in },
            onDownload: { _, _ in },
            label: { Text("Versions") }
        )
        .padding()
    }
#endif
