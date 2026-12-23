#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import FilesClient
    @testable import FilesPreview
    import FilesSupportTestSupport
    import Foundation
    import Localization
    import SwiftUI
    import Testing
    import TestUtils

    @MainActor
    @Suite(.isolatedDependencies)
    struct OpenWithFeatureTests {
        fileprivate enum Constants {
            static let downloaded = URL(fileURLWithPath: TestPath.cachedReportPDF)
            static let local = URL(fileURLWithPath: "/device/\(SampleName.notesText)")
            static let editor = MacOpenWithApp(
                url: URL(fileURLWithPath: "/Applications/Editor.app"),
                name: "Editor",
                icon: Image(systemName: "doc")
            )
        }

        private struct Opened: Equatable {
            let source: URL
            let name: String
            let app: URL?
        }

        private let report = BrowseFixtures.file(SampleName.reportPDF, in: TestFolder.docs)
        private let failures = LockIsolated<[String]>([])
        private let opened = LockIsolated<[Opened]>([])

        fileprivate func store(
            source: SystemShareSource,
            download: @escaping @Sendable (URL, FileItem) async throws -> URL = { _, _ in Constants.downloaded },
            open: @escaping @MainActor @Sendable (URL, String, URL?) async throws -> Void = { _, _, _ in }
        ) -> TestStoreOf<OpenWithFeature> {
            let failures = failures
            let opened = opened
            return TestStore(initialState: OpenWithFeature.State(source: source, apps: nil)) {
                OpenWithFeature(onFailure: { message in failures.withValue { $0.append(message) } })
            } withDependencies: {
                $0.filesClient.downloadRawFile = download
                $0.workspaceClient.open = { url, name, app in
                    opened.withValue { $0.append(Opened(source: url, name: name, app: app)) }
                    try await open(url, name, app)
                }
                $0.workspaceClient.readText = { _ in TestValue.hello }
                $0.uuid = .incrementing
            }
        }

        @Test("A server file is downloaded, then opened in the chosen app")
        func downloadsThenOpens() async {
            let store = store(source: .remote(report, serverURL: BrowseTestSupport.serverURL))

            await store.send(.openButtonTapped(Constants.editor)) { $0.phase = .working }
            await store.receive(\.finished) { $0.phase = .idle }

            #expect(opened.value == [Opened(
                source: Constants.downloaded,
                name: report.name,
                app: Constants.editor.url
            )])
        }

        @Test("A local file is opened in the default app without downloading")
        func opensLocalFile() async {
            let store = store(
                source: .local(Constants.local),
                download: { _, _ in throw FilesClientError.offline }
            )

            await store.send(.openButtonTapped(nil)) { $0.phase = .working }
            await store.receive(\.finished) { $0.phase = .idle }

            #expect(opened.value == [Opened(source: Constants.local, name: SampleName.notesText, app: nil)])
        }

        @Test("A failed download or open marks the failure, reports it and allows another try")
        func failureIsReported() async {
            let store = store(
                source: .remote(report, serverURL: BrowseTestSupport.serverURL),
                download: { _, _ in throw FilesClientError.offline }
            )

            await store.send(.openButtonTapped(nil)) { $0.phase = .working }
            await store.receive(\.failed) { $0.phase = .failed }
            #expect(store.state.errorMessage == L10n.OpenWith.failed)
            #expect(failures.value == [L10n.OpenWith.failed])
            #expect(opened.value.isEmpty)

            await store.send(.openButtonTapped(nil)) { $0.phase = .working }
            await store.receive(\.failed) { $0.phase = .failed }
        }

        @Test("A source with no file fails without a download")
        func unavailableFails() async {
            let store = store(source: .unavailable)

            await store.send(.openButtonTapped(nil)) { $0.phase = .working }
            await store.receive(\.failed) { $0.phase = .failed }
        }

        @Test("View as Text shows the file's text")
        func viewsAsText() async {
            let store = store(source: .local(Constants.local))

            await store.send(.viewAsTextButtonTapped) { $0.phase = .working }
            await store.receive(\.textRead) {
                $0.phase = .idle
                $0.rawText = RawTextDocument(id: UUID(0), name: SampleName.notesText, text: TestValue.hello)
            }
        }
    }
#endif

#if os(macOS)
    extension OpenWithFeatureTests {
        @Test("Dismissing the text sheet lets the text go")
        func dismissingTheTextSheet() async {
            let store = store(source: .local(Constants.local))

            await store.send(.viewAsTextButtonTapped) { $0.phase = .working }
            await store.receive(\.textRead) {
                $0.phase = .idle
                $0.rawText = RawTextDocument(id: UUID(0), name: SampleName.notesText, text: TestValue.hello)
            }
            await store.send(.binding(.set(\.rawText, nil))) { $0.rawText = nil }
        }

        @Test("Print downloads a printable server file, sends it to the printer and goes idle")
        func printsAPrintableFile() async {
            let printed = LockIsolated<[URL]>([])
            let store = TestStore(initialState: OpenWithFeature.State(
                source: .remote(report, serverURL: BrowseTestSupport.serverURL),
                apps: nil
            )) {
                OpenWithFeature(onFailure: { _ in })
            } withDependencies: {
                $0.filesClient.downloadRawFile = { _, _ in Constants.downloaded }
                $0.workspaceClient.print = { url, _ in printed.withValue { $0.append(url) } }
            }

            await store.send(.printButtonTapped) { $0.phase = .working }
            await store.receive(\.finished) { $0.phase = .idle }

            #expect(printed.value == [Constants.downloaded])
        }

        @Test("Print does nothing for a file that cannot be printed")
        func ignoresAnUnprintableFile() async {
            let store = TestStore(initialState: OpenWithFeature.State(
                source: .local(URL(fileURLWithPath: "/device/\(TestFile.archive)")),
                apps: nil
            )) {
                OpenWithFeature(onFailure: { _ in })
            }

            await store.send(.printButtonTapped)
        }

        @Test(
            "View as Text is offered for text and source files and for names with no extension, not for others",
            arguments: [
                (SampleName.notesText, true),
                ("main.swift", true),
                ("Makefile", true),
                ("photo.png", false),
                (SampleName.reportPDF, false),
                ("data.zzunknown", false),
            ]
        )
        func viewAsTextFollowsTheFileType(name: String, canView: Bool) {
            let state = OpenWithFeature.State(source: .local(URL(fileURLWithPath: "/device/\(name)")), apps: nil)

            #expect(state.canViewAsText == canView)
        }

        @Test("A file with no name cannot be viewed as text")
        func anUnavailableSourceCannotBeViewedAsText() {
            #expect(!OpenWithFeature.State(source: .unavailable, apps: nil).canViewAsText)
        }

        @Test("Working and failed phases are reported for the spinner and the message")
        func phasesDriveTheSpinnerAndTheMessage() {
            var state = OpenWithFeature.State(source: .unavailable, apps: nil)
            #expect(!state.isWorking)
            #expect(state.errorMessage == nil)

            state.phase = .working
            #expect(state.isWorking)

            state.phase = .failed
            #expect(!state.isWorking)
            #expect(state.errorMessage == L10n.OpenWith.failed)
        }
    }
#endif
