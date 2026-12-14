#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesClient
    import FilesSupport
    import Localization
    import SwiftUI

    public extension OfflineFileStore {
        func keptCopy(of item: FileItem) -> @Sendable () -> URL? {
            let store = self
            return { store.localURLIgnoringStaleness(item) }
        }
    }

    @MainActor
    public enum MacLocalFileAction: CaseIterable {
        case share
        case copy
        case save

        var title: String {
            switch self {
            case .share: L10n.Common.share
            case .copy: L10n.Browse.actionCopy
            case .save: SaveActionStyle.title
            }
        }

        var menuIcon: Image {
            switch self {
            case .share: MenuIcon.systemShare.image
            case .copy: MenuIcon.copy.image
            case .save: MenuIcon.download.image
            }
        }

        var panelIcon: Image {
            switch self {
            case .share: MenuIcon.systemShare.image
            case .copy: MenuIcon.duplicate.image
            case .save: MenuIcon.download.image
            }
        }
    }

    public struct MacLocalFileMenuItems: View {
        let perform: @MainActor (MacLocalFileAction) -> Void

        public init(perform: @escaping @MainActor (MacLocalFileAction) -> Void) {
            self.perform = perform
        }

        public var body: some View {
            ForEach(MacLocalFileAction.allCases, id: \.self) { action in
                Button {
                    perform(action)
                } label: {
                    Label { Text(action.title) } icon: { action.menuIcon }
                }
                .tint(.primaryDS)
            }
        }
    }

    public struct MacLocalFilePanelRows: View {
        let perform: @MainActor (MacLocalFileAction) -> Void

        public init(perform: @escaping @MainActor (MacLocalFileAction) -> Void) {
            self.perform = perform
        }

        public var body: some View {
            ForEach(MacLocalFileAction.allCases, id: \.self) { action in
                ActionMenuButton(action.title, icon: action.panelIcon) {
                    perform(action)
                }
            }
        }
    }

    #Preview("Context menu") {
        Menu(L10n.Common.more) {
            MacLocalFileMenuItems { _ in }
        }
        .padding()
        .background(Color.regularCard)
    }

    #Preview("Panel") {
        ActionMenuPanel {
            MacLocalFilePanelRows { _ in }
        }
        .padding()
        .background(Color.regularCard)
    }
#endif
