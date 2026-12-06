import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Localization
import SwiftUI

struct RegularOfflineManagePane: View {
    let store: StoreOf<OfflineManageFeature>
    @Environment(\.dismiss) private var dismiss

    private var crumbs: [PathCrumb] {
        #if os(iOS)
            [PathCrumb(title: L10n.Settings.sectionStorage, path: "")]
        #else
            []
        #endif
    }

    var body: some View {
        PaneCard(
            title: L10n.Offline.manageTitle,
            subtitle: L10n.Offline.available(FileSizeFormat.string(store.totalBytes)),
            crumbs: crumbs,
            onCrumbTapped: { _ in dismiss() }
        ) {
            FormPage {
                FormGroup {
                    if store.isEmpty {
                        FormRow {
                            Text(L10n.Offline.manageEmpty).foregroundStyle(Color.macChromeSecondary)
                        } control: {
                            EmptyView()
                        }
                    }
                    ForEach(store.usages) { usage in
                        row(usage)
                    }
                }
            }
        } tools: {
            #if os(macOS)
                Button(action: { dismiss() }, label: {
                    Label { Text(L10n.Settings.sectionStorage) } icon: { IconKit.back }
                        .labelStyle(.titleAndIcon)
                })
                .buttonStyle(.macDS(.secondary))
            #endif
        }
        .navigationTitle(L10n.Offline.manageTitle)
        .toolbar(removing: .title)
        .navigationBarBackButtonHidden()
        #if os(iOS)
            .toolbar(.hidden, for: .navigationBar)
            .background(SwipeBackEnabler())
        #endif
            .offlineRemovalAlert(
                store.removal,
                onConfirm: { store.send(.removeConfirmed, animation: DSMotion.listDiff) },
                onCancel: { store.send(.removeCancelled) }
            )
            .task { store.send(.onAppear) }
    }

    private func row(_ usage: OfflinePinnedRootUsage) -> some View {
        FormRow {
            HStack(spacing: .space12) {
                ItemIcon(name: usage.displayName, isDirectory: usage.root.isDirectory)
                FormRowTitle(title: usage.displayName, subtitle: Self.location(of: usage))
            }
        } control: {
            HStack(spacing: .space16) {
                Text(FileSizeFormat.string(usage.sizeBytes))
                    .foregroundStyle(Color.macChromeSecondary)
                    .monospacedDigit()
                Button(L10n.Common.remove, role: .destructive) {
                    store.send(.removeTapped(path: usage.root.path))
                }
                .buttonStyle(.macDS(.secondary, size: .small))
            }
        }
    }
}

extension RegularOfflineManagePane {
    static func location(of usage: OfflinePinnedRootUsage) -> String {
        let parent = (usage.root.path as NSString).deletingLastPathComponent
        return parent.isEmpty ? L10n.Browse.myFiles : parent
    }
}

#Preview("Items") {
    var state = OfflineManageFeature.State()
    state.usages = [
        OfflinePinnedRootUsage(
            root: OfflinePinnedRoot(path: SampleName.documents, isDirectory: true),
            sizeBytes: 45_000_000
        ),
        OfflinePinnedRootUsage(
            root: OfflinePinnedRoot(path: "Photos/trip.jpg", isDirectory: false),
            sizeBytes: 3_200_000
        ),
    ]
    return RegularOfflineManagePane(store: Store(initialState: state) { EmptyReducer() })
        .previewCanvas(.settingsPane)
}

#Preview("Empty") {
    RegularOfflineManagePane(store: Store(initialState: OfflineManageFeature.State()) { EmptyReducer() })
        .previewCanvas(.settingsPane)
}
