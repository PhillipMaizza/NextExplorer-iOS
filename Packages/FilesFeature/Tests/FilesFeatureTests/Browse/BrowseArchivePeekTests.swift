import CoreModels
import FilesSupportTestSupport
#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    @testable import FilesArchive
    import FilesClient
    @testable import FilesFeature
    import Foundation
    import Testing
    import TestUtils

    @Suite(.isolatedDependencies)
    @MainActor
    struct BrowseArchivePeekTests {
        private let bundle = BrowseFixtures.file(TestFile.archive, kind: TestKind.archive)
        private let downloaded = URL(fileURLWithPath: "/tmp/\(TestFile.archive)")

        private func peeking(_ browser: ArchiveBrowserFeature.State? = nil) -> BrowseFeature.State {
            var state = BrowseFixtures.loadedState(items: [bundle])
            state.archiveExtensions = [TestKind.archive]
            state.preview.previewItem = bundle
            state.archiveBrowser = browser ?? ArchiveBrowserFeature.State(
                archive: bundle,
                serverURL: BrowseTestSupport.serverURL
            )
            return state
        }

        @Test(
            "Closing the peek drops the archive browser and its unpacked files, and releases a local copy only",
            arguments: [(ArchiveBrowserFeature.Source.server, 0), (.local(URL(fileURLWithPath: "/tmp/a.zip")), 1)]
        )
        func closingReleases(source: ArchiveBrowserFeature.Source, releases: Int) async {
            let released = LockIsolated(0)
            let removed = LockIsolated<[URL]>([])
            var browser = ArchiveBrowserFeature.State(archive: bundle, serverURL: BrowseTestSupport.serverURL)
            browser.source = source
            let store = BrowseFixtures.store(peeking(browser)) {
                $0.archiveReader.release = { _ in released.withValue { $0 += 1 } }
                $0.sessionScratchStore.remove = { url in removed.withValue { $0.append(url) } }
            }

            await store.send(.previewDismissed)
            await store.receive(\.preview.dismissed) {
                $0.preview.previewItem = nil
                $0.archiveBrowser = nil
            }
            await store.receive(\.preview.delegate.closed)
            await store.receive(.delegate(.previewClosed))
            await store.finish()
            #expect(released.value == releases)
            #expect(removed.value == [ArchiveBrowserFeature.scratchDirectory(for: bundle)])
        }

        @Test(
            "A preset archive browser in any phase is driven by its own actions",
            arguments: [DataPhase.failed(SampleName.reportPDF), .loaded]
        )
        func presetPhaseRetries(phase: DataPhase) async {
            var browser = ArchiveBrowserFeature.State(archive: bundle, serverURL: BrowseTestSupport.serverURL)
            browser.source = .server
            browser.phase = phase
            let store = BrowseFixtures.store(peeking(browser)) {
                $0.filesClient.listArchive = { _, _, inside in ArchiveListing(inside: inside, entries: []) }
            }

            await store.send(.archiveBrowser(.presented(.retryButtonTapped))) {
                $0.archiveBrowser?.phase = .loading
            }
            await store.receive(\.archiveBrowser.presented.levelResponse) {
                $0.archiveBrowser?.levels[""] = []
                $0.archiveBrowser?.phase = .loaded
            }
        }
    }
#endif
