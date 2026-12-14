import ComposableArchitecture
import CoreModels
import DesignSystem
@testable import FilesSettings
import FilesSettingsTestSupport
import Foundation
import Localization
import Testing
import TestUtils
import TipJarFeature

@Suite(.isolatedDependencies)
@MainActor
struct SettingsTipJarAndPagesTests: SettingsFeatureTestSupport {
    @Test("The open section pages are kept in the state so they survive the tab bar rebuilding its views")
    func openPagesAreKept() async {
        let store = TestStore(initialState: makeState()) { SettingsFeature() }

        await store.send(.pagesChanged([.general, .display])) { $0.pages = [.general, .display] }
        await store.send(.pagesChanged([])) { $0.pages = [] }
    }

    @Test("The tip jar opens, a tip closes it and shows the thanks, and the toast is cleared once shown")
    func aTipClosesTheJarAndThanksOnce() async {
        let store = TestStore(initialState: makeState()) { SettingsFeature() }

        await store.send(.tipJarButtonTapped) { $0.tipJar = TipJarFeature.State() }
        await store.send(.tipJar(.presented(.delegate(.tipped)))) {
            $0.tipJar = nil
            $0.tipToast = DSToastNotice(L10n.TipJar.toastThanks, serial: 1)
        }
        await store.send(.tipToastDismissed) { $0.tipToast = nil }
    }

    @Test("Thanking a tip made elsewhere closes the jar and shows the toast too")
    func tipThankedClosesTheJar() async {
        var state = makeState()
        state.tipJar = TipJarFeature.State()
        let store = TestStore(initialState: state) { SettingsFeature() }

        await store.send(.tipThanked) {
            $0.tipJar = nil
            $0.tipToast = DSToastNotice(L10n.TipJar.toastThanks, serial: 1)
        }
    }

    @Test("A second thanks while the first toast is still up is a new toast")
    func aSecondThanksGetsANewSerial() async {
        var state = makeState()
        state.tipToast = DSToastNotice(L10n.TipJar.toastThanks, serial: 1)
        let store = TestStore(initialState: state) { SettingsFeature() }

        await store.send(.tipThanked) {
            $0.tipToast = DSToastNotice(L10n.TipJar.toastThanks, serial: 2)
        }
    }

    @Test("Dismissing the tip jar sheet closes it without a thanks toast")
    func dismissingTheJarShowsNoToast() async {
        var state = makeState()
        state.tipJar = TipJarFeature.State()
        let store = TestStore(initialState: state) { SettingsFeature() }

        await store.send(.tipJar(.dismiss)) { $0.tipJar = nil }
    }
}
