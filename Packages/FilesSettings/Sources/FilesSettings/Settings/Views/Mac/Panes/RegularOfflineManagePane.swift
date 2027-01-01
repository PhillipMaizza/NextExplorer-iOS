import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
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
            subtitle: store.totalBytes.map { L10n.Offline.available(FileSizeFormat.string($0)) },
            crumbs: crumbs,
            onCrumbTapped: { _ in dismiss() }
        ) {
            FormPage {
                FormGroup {
                    if store.isEmpty {
                        FormRow {
                            Text(L10n.Offline.manageEmpty).foregroundStyle(Color.regularChromeSecondary)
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
                .buttonStyle(.ds(.secondary))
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
                Text(usage.sizeBytes.map(FileSizeFormat.string) ?? "")
                    .foregroundStyle(Color.regularChromeSecondary)
                    .monospacedDigit()
                Button(L10n.Common.remove, role: .destructive) {
                    store.send(.removeButtonTapped(path: usage.root.path))
                }
                .buttonStyle(.ds(.secondary, size: .small))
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
    state.usages = IdentifiedArray(uniqueElements: OfflinePreviewData.pinned)
    return RegularOfflineManagePane(store: Store(initialState: state) { EmptyReducer() })
        .previewCanvas(.settingsPane)
}

#Preview("Empty") {
    RegularOfflineManagePane(store: Store(initialState: OfflineManageFeature.State()) { EmptyReducer() })
        .previewCanvas(.settingsPane)
}
