import ComposableArchitecture
import CoreModels
import DesignSystem
import SampleData
import SwiftUI
import TipJarFeature

/// The Support the project sheet. iPhone hosts it in Settings, iPad in the main
/// shell so the sidebar link opens it in place. On the Mac both the main window (its sidebar
/// link) and the Settings window (its Info pane) host it, and the one that was active when it
/// was opened shows it.
public struct TipJarPresentation: ViewModifier {
    enum Host {
        case shell, settings
    }

    @Bindable var store: StoreOf<SettingsFeature>
    var host = Host.shell

    public init(store: StoreOf<SettingsFeature>) {
        self.init(store: store, host: .shell)
    }

    init(store: StoreOf<SettingsFeature>, host: Host) {
        self.store = store
        self.host = host
    }

    @Environment(\.isRegularLayout) private var isRegularLayout

    private var isHost: Bool {
        host == .shell ? isRegularLayout : !isRegularLayout
    }

    #if os(macOS)
        @State private var ownership = TipJarOwnership.elsewhere
    #endif

    private var shouldShowSheet: Bool {
        #if os(macOS)
            ownership.showsSheet
        #else
            isHost
        #endif
    }

    private var tipJarStore: Binding<StoreOf<TipJarFeature>?> {
        Binding(
            get: { shouldShowSheet ? store.scope(state: \.tipJar, action: \.tipJar.presented) : nil },
            set: { newValue in
                if newValue == nil, store.tipJar != nil {
                    store.send(.tipJar(.dismiss))
                }
            }
        )
    }

    public func body(content: Content) -> some View {
        content
            .tipJarSheet(tipJarStore, reportURL: AppLinks.supportMail) { store.send(.tipJar(.dismiss)) }
        #if os(macOS)
            .onWindowPromptChange(for: TipJarPresentation.self, of: store.tipJar != nil) { isPending, isOwner in
                ownership.promptChanged(isPending: isPending, isOwner: isOwner)
            }
        #endif
    }
}

#Preview("Tip jar") {
    var state = SettingsFeature.State(
        serverURL: SampleServer.cloudURL,
        user: User.preview
    )
    state.tipJar = TipJarFeature.State()
    return Color.clear
        .previewCanvas(.sheet)
        .modifier(TipJarPresentation(store: Store(initialState: state) { SettingsFeature() }, host: .settings))
}
