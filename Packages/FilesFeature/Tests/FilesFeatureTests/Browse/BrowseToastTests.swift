import ComposableArchitecture
@testable import FilesFeature
import FilesSettings
import FilesSupportTestSupport
import NXTSwiftUI
import SwiftUI
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowseToastTests {
    @Test("A raised toast stays until it is dismissed, and a dismissal keeps the count")
    func raisedToastIsDismissed() async {
        let store = BrowseFixtures.store()

        await store.send(.toastRaised(.failure(TestFailure.nope))) {
            $0.toast.raise(.failure(TestFailure.nope))
        }
        #expect(store.state.toast.kind == .failure(TestFailure.nope))
        await store.send(.toastDismissed) {
            $0.toast.dismiss()
        }
        #expect(store.state.toast.kind == nil)
        #expect(store.state.toast.count == 1)
    }

    @Test("The same message twice in a row is two toasts with two ids, so the second restarts the timer")
    func identicalToastsGetDistinctIDs() async {
        let store = BrowseFixtures.store()

        await store.send(.toastRaised(.success(TestFailure.nope))) { $0.toast.raise(.success(TestFailure.nope)) }
        let first = store.state.toast.id
        await store.send(.toastRaised(.success(TestFailure.nope))) { $0.toast.raise(.success(TestFailure.nope)) }
        #expect(store.state.toast.id != first)
    }

    @Test("A failed change from the versions menu raises a failure toast")
    func menuFailureRaisesFailure() async {
        let store = BrowseFixtures.store()

        await store.send(.inspectorVersions(.changeFailed(TestFailure.nope, fileID: "a", isFromMenu: true))) {
            $0.inspectorVersions.menuNotice = VersionsMenuNotice(kind: .failure, message: TestFailure.nope, serial: 1)
            #if os(iOS)
                $0.padToast.raise(.failure(TestFailure.nope))
            #else
                $0.toast.raise(.failure(TestFailure.nope))
            #endif
        }
    }

    @Test("A successful change from the versions menu raises a success toast, once per notice")
    func menuSuccessRaisesSuccess() async {
        let store = BrowseFixtures.store()

        await store.send(.inspectorVersions(.menuSucceeded(TestFailure.nope))) {
            $0.inspectorVersions.menuNotice = VersionsMenuNotice(kind: .success, message: TestFailure.nope, serial: 1)
            #if os(iOS)
                $0.padToast.raise(.success(TestFailure.nope))
            #else
                $0.toast.raise(.success(TestFailure.nope))
            #endif
        }
        await store.send(.inspectorVersions(.menuSucceeded(TestFailure.nope))) {
            $0.inspectorVersions.menuNotice = VersionsMenuNotice(kind: .success, message: TestFailure.nope, serial: 2)
            #if os(iOS)
                $0.padToast.raise(.success(TestFailure.nope))
            #else
                $0.toast.raise(.success(TestFailure.nope))
            #endif
        }
    }

    @Test("A presentation opens, switches and closes through one action", arguments: [
        BrowsePresentation.sort, .peek, .upload(.files)
    ])
    func presentationChanges(_ presentation: BrowsePresentation) async {
        let store = BrowseFixtures.store()

        await store.send(.presentedChanged(presentation)) { $0.presented = presentation }
        await store.send(.presentedChanged(nil)) { $0.presented = nil }
    }

    @Test("A shown binding reads the state when asked, and forwards only a close")
    @MainActor
    func shownBindingForwardsOnlyClose() {
        final class Probe {
            var isShown = false
            var dismissals = 0
        }
        let probe = Probe()
        let binding = Binding<Bool>.shown(probe.isShown, onDismiss: { probe.dismissals += 1 })

        probe.isShown = true
        #expect(binding.wrappedValue)
        binding.wrappedValue = true
        #expect(probe.dismissals == 0)
        binding.wrappedValue = false
        #expect(probe.dismissals == 1)
    }

    @Test("The inspector's message shows on the iPad's own toast and on the Mac's screen toast, then dismisses")
    func inspectorToastGoesToItsOwnSurface() async {
        let store = BrowseFixtures.store()

        await store.send(.inspectorToastRaised(.failure(TestFailure.nope))) {
            #if os(iOS)
                $0.padToast.raise(.failure(TestFailure.nope))
            #else
                $0.toast.raise(.failure(TestFailure.nope))
            #endif
        }
        #if os(iOS)
            await store.send(.padToastDismissed) { $0.padToast.dismiss() }
            #expect(store.state.padToast.kind == nil)
            #expect(store.state.toast.kind == nil)
        #else
            await store.send(.padToastDismissed)
        #endif
    }
}
