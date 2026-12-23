#if os(macOS)
    import ComposableArchitecture
    @testable import FilesFeature
    import FilesSettings
    import Foundation
    import Localization
    import Testing
    import TestUtils

    @Suite(.isolatedDependencies)
    @MainActor
    struct DownloadActivityTests: MainTabTestSupport {
        private func activity(_ configure: (inout OfflineDownloadProgress) -> Void) -> DownloadActivity {
            let state = makeState { $0.$offlineProgress.withLock(configure) }
            let store = Store(initialState: state) { MainTabFeature() }
            return DownloadActivity(store: store, locale: MockDate.english)
        }

        @Test(
            "The toolbar ring runs while a download is active, starts at zero when it has no fraction, and is gone idle"
        )
        func ringProgressFollowsActivity() {
            let downloading = activity {
                $0.phase = .downloading
                $0.filesTotal = 4
                $0.filesDone = 1
                $0.unitsDone = 1
            }
            #expect(downloading.ringProgress == 0.25)
            #expect(activity { $0.phase = .preparing }.ringProgress == .zero)
            #expect(activity { $0.phase = .idle }.ringProgress == nil)
            #expect(activity { $0.phase = .failed(TestID.name()) }.ringProgress == nil)
        }

        @Test("A downloading offline run is one active row with its file count")
        func downloadingRunIsAnActiveRow() {
            let activity = activity {
                $0.phase = .downloading
                $0.filesTotal = 4
                $0.filesDone = 1
                $0.unitsDone = 1
            }

            #expect(activity.isActive)
            #expect(activity.offlineRow?.id == DownloadActivity.offlineRowID)
            #expect(activity.offlineRow?.subtitle == L10n.Offline.progressCount(2, 4))
            #expect(activity.offlineRow?.status == .running(progress: 0.25, detail: nil))
            #expect(activity.fraction == 0.25)
        }

        @Test("Preparing shows an indeterminate row with no file count")
        func preparingIsIndeterminate() {
            let activity = activity { $0.phase = .preparing }

            #expect(activity.isActive)
            #expect(activity.offlineRow?.status == .running(progress: nil, detail: nil))
            #expect(activity.offlineRow?.subtitle == nil)
        }

        @Test("A failed run stays as a failed row and counts as a failure, not activity")
        func failedRunIsAFailedRow() {
            let activity = activity { $0.phase = .failed(TestFailure.lostConnection) }

            #expect(!activity.isActive)
            #expect(activity.hasFailures)
            #expect(activity.failureTitle == TestFailure.lostConnection)
            #expect(activity.offlineRow?.status == .failed(TestFailure.lostConnection))
            #expect(activity.notification() == nil)
        }

        @Test(
            "An idle or finished run shows no row and no notification",
            arguments: [OfflineDownloadProgress.Phase.idle, .completed]
        )
        func idleRunShowsNothing(phase: OfflineDownloadProgress.Phase) {
            let activity = activity { $0.phase = phase }

            #expect(!activity.isActive)
            #expect(activity.offlineRow == nil)
            #expect(activity.notification() == nil)
        }
    }
#endif
