import FilesShareLinks
#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSupport
    import Localization
    import SwiftUI

    /// The Mac Shared screen under the toolbar: the people strip, the outline table and the
    /// inspector beside the selected item. The inspector follows the selection: selecting one row
    /// shows it, deselecting (empty space, ⌘ click or Escape) hides it.
    struct MacSharedContent<Header: View, Peek: ViewModifier>: View {
        let store: StoreOf<SharedFeature>
        let filePreview: SharedFilePreview
        let peek: @MainActor (SharedPeekRequest) -> Peek
        let onToast: (DSToastMessage) -> Void
        @ViewBuilder let header: () -> Header

        @State private var selection: Set<SharedTableRow.ID> = []
        @State private var isPeeking = false

        private var segment: SharedFeature.Segment {
            store.segment
        }

        /// The selected item with every share on it, read live so edits and deletes show at once.
        /// Nil once the item is gone.
        private var inspectedItem: SharedFeature.Item? {
            guard selection.count == 1, let id = selection.first else {
                return nil
            }
            return store.state.item(for: SharedFeature.Detail(segment: segment, id: id.itemID))
        }

        private var selectedShareID: Share.ID? {
            guard selection.count == 1, case let .share(id, _) = selection.first else { return nil }
            return id
        }

        var body: some View {
            let item = inspectedItem
            VStack(spacing: 0) {
                header()
                SharedFilterStrip(store: store, segment: segment)
                MacSharedTable(
                    store: store,
                    segment: segment,
                    selection: $selection,
                    isPeeking: $isPeeking,
                    onOpen: open,
                    peek: peek,
                    onToast: onToast
                )
                .id(segment)
            }
            .inspectorPane(isOpen: item != nil, onClose: { selection = [] }) {
                if let item {
                    SharedInspector(
                        store: store,
                        segment: segment,
                        item: item,
                        selectedShareID: selectedShareID,
                        onSelectShare: { selection = [.share($0, item: item.id)] },
                        onOpen: open,
                        filePreview: filePreview,
                        onToast: onToast
                    )
                }
            }
            .onChange(of: segment) { _, _ in selection = [] }
        }

        private func open(_ share: Share) {
            if share.isDirectory {
                afterMouseUp {
                    selection = []
                    store.send(.openButtonTapped(share))
                }
            } else if share.receivedFileItem != nil {
                isPeeking = true
            }
        }

        private func afterMouseUp(_ work: @escaping @MainActor () -> Void) {
            guard NSEvent.pressedMouseButtons != 0 else {
                DispatchQueue.main.async(execute: work)
                return
            }
            let monitor = MouseUpMonitor()
            monitor.token = NSEvent.addLocalMonitorForEvents(matching: .leftMouseUp) { event in
                if let token = monitor.token {
                    NSEvent.removeMonitor(token)
                    monitor.token = nil
                    DispatchQueue.main.async(execute: work)
                }
                return event
            }
        }
    }

    private final class MouseUpMonitor {
        var token: Any?
    }

    @MainActor
    private func contentPreview(
        _ segment: SharedFeature.Segment,
        mutate: (inout SharedFeature.State) -> Void = { _ in }
    ) -> some View {
        sharedPanePreview(segment, mutate: mutate) { store in
            MacSharedContent(
                store: store,
                filePreview: { _, _ in nil },
                peek: { _ in EmptyModifier() },
                onToast: { _ in }
            ) {
                PaneHeader(title: L10n.Shared.navigationTitle, inset: PaneInset.sectionHeader)
            }
        }
        .previewCanvas(.window)
    }

    #Preview("Content: by me") {
        contentPreview(.byMe)
    }

    #Preview("Content: by me, dark") {
        contentPreview(.byMe)
            .preferredColorScheme(.dark)
    }

    #Preview("Content: with me") {
        contentPreview(.withMe)
    }

    #Preview("Content: two people picked") {
        contentPreview(.byMe) { $0.filters[.byMe] = .people(["u2", "u6"]) }
    }
#endif
