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

    @Test("The support page opens and closes")
    func theSupportPageOpensAndCloses() async {
        let store = TestStore(initialState: makeState()) { SettingsFeature() }

        await store.send(.tipJarButtonTapped) { $0.tipJar = TipJarFeature.State() }
        await store.send(.tipJar(.dismiss)) { $0.tipJar = nil }
    }
}
