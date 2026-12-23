import ComposableArchitecture
import FilesClient
@testable import FilesPreview
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct GalleryFetchFeatureTests {
    private typealias Feature = GalleryFetchFeature<String>

    private enum Constants {
        static let text = "Meeting notes"
        static let failureMessage = "Could not load"
    }

    private func load(
        isNear: Bool = true,
        preloaded: String? = nil,
        fetch: @escaping @Sendable () async throws -> String = { Constants.text }
    ) -> Feature.Action {
        .loadRequested(.init(
            isNear: isNear, preloaded: preloaded, failureMessage: Constants.failureMessage, fetch: fetch
        ))
    }

    private func makeStore(_ state: Feature.State = .init()) -> TestStoreOf<Feature> {
        TestStore(initialState: state) { Feature() }
    }

    @Test
    func aNearPageFetchesAndShowsItsText() async {
        let store = makeStore()
        await store.send(load())
        await store.receive(\.fetched) { $0.phase = .loaded(Constants.text) }
    }

    @Test
    func aPreloadedValueShowsAtOnceWithoutFetching() async {
        let store = makeStore()
        await store.send(load(preloaded: Constants.text, fetch: { throw FilesClientError.sessionExpired })) {
            $0.phase = .loaded(Constants.text)
        }
    }

    @Test(
        "a transport error shows the page's own message, any other error its own",
        arguments: [
            (FilesClientError.network(TestFailure.offline), Constants.failureMessage),
            (.sessionExpired, FilesClientError.sessionExpired.userMessage),
            (.offline, FilesClientError.offline.userMessage),
            (.server(statusCode: 500), FilesClientError.server(statusCode: 500).userMessage),
            (.forbidden(message: nil), FilesClientError.forbidden(message: nil).userMessage),
        ]
    )
    func aFailedFetchShowsAMessage(error: FilesClientError, message: String) async {
        let store = makeStore()
        await store.send(load(fetch: { throw error }))
        await store.receive(\.fetched) { $0.phase = .failed(message) }
    }

    @Test
    func aPageFarFromTheOneOnScreenLetsGoOfItsText() async {
        let store = makeStore(.init(phase: .loaded(Constants.text)))
        await store.send(load(isNear: false)) { $0.phase = .loading }
    }

    @Test
    func aLoadedPageIsNotFetchedAgain() async {
        let store = makeStore(.init(phase: .loaded(Constants.text)))
        await store.send(load(fetch: { throw FilesClientError.sessionExpired }))
    }

    @Test
    func retryGoesBackToLoadingAndBumpsTheAttempt() async {
        let store = makeStore(.init(phase: .failed(Constants.failureMessage)))
        await store.send(.retryButtonTapped) {
            $0.phase = .loading
            $0.attempt = 1
        }
    }
}
