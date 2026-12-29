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

    var body: some View {
        page
            .offlineRemovalAlert(
                store.removal,
                onConfirm: { store.send(.removeConfirmed, animation: DSMotion.listDiff) },
                onCancel: { store.send(.removeCancelled) }
            )
            .task { store.send(.onAppear) }
    }

    private var subtitle: String? {
        store.totalBytes.map { L10n.Offline.available(FileSizeFormat.string($0)) }
    }

    private var page: some View {
        #if os(macOS)
            PaneCard(title: L10n.Offline.manageTitle, subtitle: subtitle) {
                usages
            } tools: {
                Button(action: { dismiss() }, label: {
                    Label { Text(L10n.Settings.sectionStorage) } icon: { IconKit.back }
                        .labelStyle(.titleAndIcon)
                })
                .buttonStyle(.ds(.secondary))
            }
            .navigationTitle(L10n.Offline.manageTitle)
            .toolbar(removing: .title)
            .navigationBarBackButtonHidden()
        #else
            PadPushedPage(title: L10n.Offline.manageTitle, subtitle: subtitle, onBack: { dismiss() }) {
                usages
            }
        #endif
    }

    private var usages: some View {
        FormPage {
            FormGroup {
                if store.isEmpty {
                    FormRow {
                        Text(L10n.Offline.manageEmpty).foregroundStyle(Color.secondaryDS)
                    } control: {
                        EmptyView()
                    }
                }
                ForEach(store.usages) { usage in
                    row(usage)
                }
            }
        }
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
                    .foregroundStyle(Color.secondaryDS)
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
