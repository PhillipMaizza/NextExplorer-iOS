#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    private enum Metrics {
        static let icon: CGFloat = .iconMedium
        static let itemWidth: CGFloat = .size72
        static let shadowRadius: CGFloat = .space16
    }

    struct BrowseSelectionBar: View {
        let store: StoreOf<BrowseFeature>
        let onShareLink: (FileItem) -> Void

        private var availability: SelectionActionsMenu.Availability {
            store.selectionAvailability
        }

        var body: some View {
            HStack(spacing: .space8) {
                if availability.canShareKept {
                    item(L10n.PreviewToolbar.share, MenuIcon.systemShare.image) {
                        store.send(.keptShareTapped(store.selectedItems))
                    }
                } else if let single = availability.single, availability.canShare {
                    item(L10n.Browse.actionShare, MenuIcon.shareLink.image) { onShareLink(single) }
                }
                if availability.canTransfer, availability.canMove {
                    item(L10n.Browse.actionMove, MenuIcon.move.image) { store.send(
                        .bulkMoveTapped,
                        animation: DSMotion.listDiff
                    ) }
                }
                if availability.canTransfer {
                    item(L10n.Browse.actionCopy, MenuIcon.copy.image) { store.send(
                        .bulkCopyTapped,
                        animation: DSMotion.listDiff
                    ) }
                }
                if availability.canKeepOffline, let action = availability.offlineAction {
                    item(action.title, action.icon) { store.send(.bulkOfflineTapped) }
                }
                if availability.canDelete {
                    item(L10n.Browse.actionDelete, MenuIcon.delete.image, role: .destructive) {
                        store.send(.bulkDeleteTapped)
                    }
                }
                BrowseSelectionActionsMenu(store: store, onShareLink: onShareLink)
                    .frame(width: Metrics.itemWidth)
            }
            .padding(.horizontal, .space12)
            .padding(.vertical, .space12)
            .background(
                Capsule()
                    .fill(Color.macCard)
                    .shadow(color: .macCardShadow, radius: Metrics.shadowRadius)
            )
            .overlay(Capsule().strokeBorder(Color.macLine, lineWidth: .borderWidthHairline))
            .padding(.bottom, .space24)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }

        private func item(
            _ title: String,
            _ icon: Image,
            role: ButtonRole? = nil,
            action: @escaping () -> Void
        ) -> some View {
            Button(role: role, action: action) {
                VStack(spacing: .space8) {
                    icon
                        .resizable()
                        .scaledToFit()
                        .frame(width: Metrics.icon, height: Metrics.icon)
                    Text(title)
                        .type(.body2(.regular))
                        .lineLimit(1)
                        .fixedSize()
                }
                .foregroundStyle(role == .destructive ? Color.negative : Color.macChromeText)
                .padding(.horizontal, .space8)
                .frame(minWidth: Metrics.itemWidth)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    #Preview("Selection bar") {
        var state = BrowseFeature.State.preview(items: browsePreviewItems)
        state.isSelecting = true
        state.selectedItemIDs = [browsePreviewItems[1].id, browsePreviewItems[2].id]
        return BrowseSelectionBar(store: Store(initialState: state) { BrowseFeature() }, onShareLink: { _ in })
            .padding()
            .background(Color.macChrome)
            .macPalette()
    }
#endif
