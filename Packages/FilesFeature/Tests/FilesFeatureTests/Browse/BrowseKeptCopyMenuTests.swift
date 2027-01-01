#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    @testable import FilesFeature
    import FilesSupportTestSupport
    @testable import FilesTransfers
    import Foundation
    import Testing
    import TestUtils

    @Suite(.isolatedDependencies)
    @MainActor
    struct BrowseKeptCopyMenuTests {
        private let photo = BrowseFixtures.file(SampleName.notesText, size: 12)
        private let keptCopy = URL(fileURLWithPath: "/tmp/kept-copy-menu.txt")

        @Test("The kept copy is read from the offline store at the moment it is asked for")
        func theKeptCopyFollowsTheStoreInForceWhenAsked() {
            let state = BrowseFixtures.state()

            let found = withDependencies {
                $0.offlineFileStore = .inMemory(localURLs: [photo.id: keptCopy])
            } operation: { state.keptCopy(of: photo)() }
            let missing = withDependencies {
                $0.offlineFileStore = .inMemory()
            } operation: { state.keptCopy(of: photo)() }

            #expect(found == keptCopy)
            #expect(missing == nil)
        }

        @Test("A menu tap hands the chosen action and the kept copy to the local file client")
        func aMenuTapPerformsTheChosenActionOnTheKeptCopy() {
            let performed = LockIsolated<[MacLocalFileAction]>([])
            let resolved = LockIsolated<[URL?]>([])
            let perform = withDependencies {
                $0.macLocalFile.perform = { action, resolve in
                    performed.withValue { $0.append(action) }
                    resolved.withValue { $0.append(resolve()) }
                }
            } operation: { MacLocalFileAction.performer(resolving: { [keptCopy] in keptCopy }) }

            for action in MacLocalFileAction.allCases {
                perform(action)
            }

            #expect(performed.value == MacLocalFileAction.allCases)
            #expect(resolved.value == Array(repeating: keptCopy, count: MacLocalFileAction.allCases.count))
        }
    }
#endif
