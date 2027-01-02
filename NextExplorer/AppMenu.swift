import AppFeature
import ComposableArchitecture
import FilesFeature
import FilesSupport
import Localization
import SwiftUI

/// What the Mac menu bar and the iPad keyboard commands share: the sections ⌘1, ⌘2… switch to,
/// and the way a command reaches the signed in session.
enum AppMenu {
    struct Section {
        let tab: MainTabFeature.Tab
        let title: String
        let key: KeyEquivalent
    }

    @MainActor
    static func zoomItems(_ zoom: PreviewZoomActions?) -> some View {
        Group {
            Button(L10n.Menu.zoomIn) { zoom?.zoomIn() }
                .keyboardShortcut("+")
            Button(L10n.Menu.zoomOut) { zoom?.zoomOut() }
                .keyboardShortcut("-")
            Button(L10n.Menu.zoomToFit) { zoom?.zoomToFit() }
                .keyboardShortcut("0")
        }
        .disabled(zoom == nil)
    }

    /// Computed, not stored: the titles must follow a language change. The Mac lists Offline in
    /// its sidebar only.
    static func sections(includingOffline: Bool) -> [Section] {
        var sections: [Section] = [
            Section(tab: .browse, title: L10n.Tab.browse, key: "1"),
            Section(tab: .favorites, title: L10n.Tab.favorites, key: "2"),
            Section(tab: .shared, title: L10n.Tab.shared, key: "3"),
        ]
        if includingOffline {
            sections.append(Section(tab: .downloads, title: L10n.Tab.offline, key: "4"))
        }
        return sections
    }

    /// Menu items stay visible while signed out; they simply do nothing until a session exists.
    @MainActor
    static func send(_ action: MainTabFeature.Action, to store: StoreOf<AppFeature>) {
        guard case .authenticated = store.destination else { return }
        store.send(.destination(.authenticated(.mainTab(action))))
    }
}
