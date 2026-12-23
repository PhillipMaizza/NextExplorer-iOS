#if os(iOS)
    import ComposableArchitecture
    import DesignSystem
    import Localization
    import SwiftUI

    extension FileActionsMenu {
        @ViewBuilder
        var shortActions: some View {
            Section {
                getInfoAction
                sendActions
                offlineAction(removals: false)
            }
            Section {
                renameAction
                if actions.canCopy {
                    moveAction
                    copyToAction
                }
                if store.state.hasMoreActions(for: item) {
                    Menu {
                        moreActions
                    } label: {
                        Label { Text(L10n.Common.more) } icon: { IconKit.ellipsis }
                    }
                    .tint(Color.primaryDS)
                }
            }
            Section {
                offlineAction(removals: true)
                deleteAction
            }
        }

        var readActions: some View {
            Section {
                getInfoAction
                sendActions
                offlineAction(removals: false)
                offlineAction(removals: true)
            }
        }

        @ViewBuilder
        private var moreActions: some View {
            Section {
                previewAction
                versionsAction
                permissionsAction
                openInBrowserAction
                refreshSizeAction
            }
            Section {
                if actions.canCopy {
                    copyAction
                }
                if actions.canCompress {
                    archiveActions
                }
            }
            Section {
                folderMarkActions(removals: false)
                folderMarkActions(removals: true)
            }
        }
    }
#endif
