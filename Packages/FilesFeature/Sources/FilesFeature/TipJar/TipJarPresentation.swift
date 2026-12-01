import ComposableArchitecture
import CoreModels
import DesignSystem
import SwiftUI

/// The tip jar sheet and its thank you toast. iPhone hosts them in Settings, iPad in the main
/// shell so the sidebar link opens the jar in place. On the Mac both the main window (the
/// sidebar's coffee link) and the Settings window (its Info pane) host them, and the one that
/// was active when the jar was opened shows it and its toast.
struct TipJarPresentation: ViewModifier {
    enum Host {
        case shell, settings
    }

    @Bindable var store: StoreOf<SettingsFeature>
    var host = Host.shell
    @State private var tipToast: DSToastMessage?
    @Environment(\.isRegularLayout) private var isRegularLayout

    private var isHost: Bool {
        host == .shell ? isRegularLayout : !isRegularLayout
    }

    #if os(macOS)
        @State private var isSheetOwner = false
        /// Kept past the sheet closing, since the thank you toast follows the purchase.
        @State private var isToastOwner = false
    #endif

    private var shouldShowSheet: Bool {
        #if os(macOS)
            isSheetOwner
        #else
            isHost
        #endif
    }

    private var shouldShowToast: Bool {
        #if os(macOS)
            isToastOwner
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

    func body(content: Content) -> some View {
        content
            .modifier(TipJarSheetHost(store: tipJarStore) { store.send(.tipJar(.dismiss)) })
            .dsToast($tipToast)
            .onChange(of: store.tipToast) { _, message in
                guard let message, shouldShowToast else { return }
                tipToast = .success(message)
                store.send(.tipToastShown)
            }
        #if os(macOS)
            .onWindowPromptChange(for: TipJarPresentation.self, of: store.tipJar != nil) { isPending, isOwner in
                isSheetOwner = isOwner
                if isPending {
                    isToastOwner = isOwner
                }
            }
        #endif
    }
}

private struct TipJarSheetHost: ViewModifier {
    let store: Binding<StoreOf<TipJarFeature>?>
    let onClose: () -> Void
    @Environment(\.isRegularLayout) private var isRegularLayout

    func body(content: Content) -> some View {
        if isRegularLayout {
            content.sheet(item: store) { TipJarDialog(store: $0, onClose: onClose) }
        } else {
            content.dsSheet(item: store) { TipJarSheet(store: $0, onClose: onClose) }
        }
    }
}

#Preview("Tip jar") {
    var state = SettingsFeature.State(
        serverURL: URL(string: "https://cloud.example.com") ?? URL(fileURLWithPath: "/"),
        user: User.preview
    )
    state.tipJar = TipJarFeature.State()
    return Color.clear
        .previewCanvas(.sheet)
        .modifier(TipJarPresentation(store: Store(initialState: state) { SettingsFeature() }, host: .settings))
}
