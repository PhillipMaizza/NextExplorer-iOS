import Foundation
import Localization
@testable import ShareUploads
import Testing
import TestUtils
import UserNotifications

#if os(iOS)
    private let answeredStatuses: [UNAuthorizationStatus] = [.authorized, .denied, .provisional, .ephemeral]
#else
    private let answeredStatuses: [UNAuthorizationStatus] = [.authorized, .denied, .provisional]
#endif

@Suite("Upload notifications")
struct UploadNotificationTests {
    private func outcome(
        uploaded: Int,
        failures: [FailedUpload] = [],
        destination: String = TestPath.photos2026
    ) -> BatchOutcome {
        BatchOutcome(
            batchID: TestUpload.batchID, accountID: TestUpload.accountID, host: TestHost.server,
            destination: destination, uploaded: uploaded, failures: failures
        )
    }

    private func english<T>(_ body: () -> T) -> T {
        LocalizationOverride.withLanguage("en", operation: body)
    }

    @Test("A clean batch says where the files went and counts them")
    func allUploaded() {
        let one = UploadNotification(outcome: outcome(uploaded: 1))
        let many = UploadNotification(outcome: outcome(uploaded: 3))
        #expect(one.title == L10n.ShareUpload.notificationDoneTitle)
        #expect(one.body == L10n.ShareUpload.notificationDoneBody(1, Constants.folder))
        #expect(many.body == L10n.ShareUpload.notificationDoneBody(3, Constants.folder))
        #expect(!many.canRetry)
        #expect(many.subtitle == TestHost.server)
    }

    @Test("Retry is offered only when sending the same file again can work", arguments: [
        ([UploadFailureCause.tooLarge], false),
        ([.tooLarge, .network], true),
    ])
    func retryIsOfferedWhenItCanWork(causes: [UploadFailureCause], canRetry: Bool) {
        let failures = causes.map { FailedUpload(name: TestFile.aPhoto, cause: $0) }
        #expect(UploadNotification(outcome: outcome(uploaded: 0, failures: failures)).canRetry == canRetry)
    }

    @Test("The title says some files failed only when others succeeded, and all failed when none did")
    func titles() {
        let failure = [FailedUpload(name: TestFile.aPhoto, cause: .network)]
        let some = UploadNotification(outcome: outcome(uploaded: 2, failures: failure))
        let none = UploadNotification(outcome: outcome(uploaded: 0, failures: failure))
        #expect(some.title == L10n.ShareUpload.notificationFailedTitle)
        #expect(none.title == L10n.ShareUpload.notificationAllFailedTitle)
    }

    @Test("Each cause gets its own advice, with the failed name below it", arguments: [
        (UploadFailureCause.unauthorized, L10n.ShareUpload.failureUnauthorized(1)),
        (.forbidden, L10n.ShareUpload.failureForbidden(1)),
        (.serverFull, L10n.ShareUpload.failureServerFull(1)),
        (.tooLarge, L10n.ShareUpload.failureTooLarge(1)),
        (.network, L10n.ShareUpload.failureNetwork(1)),
        (.other, L10n.ShareUpload.failureOther(1)),
    ])
    func causeAwareBody(cause: UploadFailureCause, advice: String) {
        let failures = [FailedUpload(name: TestFile.aPhoto, cause: cause)]
        #expect(UploadNotification(outcome: outcome(uploaded: 0, failures: failures)).body
            == "\(advice)\n\(TestFile.aPhoto)")
    }

    @Test("Mixed causes get one line each and a long name list is cut with a count")
    func mixedCauses() {
        let failures = [
            FailedUpload(name: TestFile.aPhoto, cause: .network),
            FailedUpload(name: TestFile.bPhoto, cause: .unauthorized),
            FailedUpload(name: TestFile.cPhoto, cause: .network),
            FailedUpload(name: "d.jpg", cause: .network),
            FailedUpload(name: "e.jpg", cause: .network),
        ]
        let notification = english { UploadNotification(outcome: outcome(uploaded: 0, failures: failures)) }
        let lines = notification.body.components(separatedBy: "\n")
        #expect(lines.count == 3)
        #expect(lines[0] == english { L10n.ShareUpload.failureUnauthorized(1) })
        #expect(lines[1] == english { L10n.ShareUpload.failureNetwork(4) })
        #expect(lines[2] == "a.jpg, b.jpg, c.jpg, and 2 more")
    }

    private func names(_ count: Int) -> [String] {
        (1 ... count).map { "f\($0).jpg" }
    }

    @Test("The names are joined and the rest counted the way each language writes a list")
    func namesFollowTheLanguage() {
        func line(_ language: String, _ count: Int) -> String {
            LocalizationOverride.withLanguage(language) { UploadNotification.namesLine(names(count)) }
        }
        #expect(line("en", 1) == "f1.jpg")
        #expect(line("en", 2) == "f1.jpg and f2.jpg")
        #expect(line("en", 3) == "f1.jpg, f2.jpg, and f3.jpg")
        #expect(line("en", 6) == "f1.jpg, f2.jpg, f3.jpg, and 3 more")
        #expect(line("ja", 3) == "f1.jpg、f2.jpg、f3.jpg")
        #expect(line("ja", 6) == "f1.jpg、f2.jpg、f3.jpg、ほか3件")
        #expect(line("ru", 3) == "f1.jpg, f2.jpg и f3.jpg")
        #expect(line("ru", 6) == "f1.jpg, f2.jpg, f3.jpg и ещё 3")
        #expect(line("ar", 2) == "\u{2068}f1.jpg\u{2069} و\u{2068}f2.jpg\u{2069}")
        #expect(line("ar", 5) == "\u{2068}f1.jpg\u{2069} و\u{2068}f2.jpg\u{2069} و\u{2068}f3.jpg\u{2069} و2 أخرى")
    }

    @Test("The user info carries the batch, its account and its folder, never file names or the server", arguments: [
        [FailedUpload(name: TestFile.aPhoto, cause: .serverFull)],
        [],
    ])
    func userInfo(failures: [FailedUpload]) {
        let info = UploadNotification(outcome: outcome(uploaded: 1, failures: failures)).userInfo

        #expect(info.count == 3)
        #expect(info[UploadNotificationKey.batchID] as? String == TestUpload.batchID)
        #expect(info[UploadNotificationKey.accountID] as? String == TestUpload.accountID)
        #expect(info[UploadNotificationKey.destination] as? String == TestPath.photos2026)
    }

    @Test("Both categories hide the body behind a placeholder when previews are hidden")
    func categoriesHidePreviews() {
        let categories = UploadNotifier.categories()
        #expect(Set(categories.map(\.identifier)) == [
            UploadNotificationIdentifier.failedCategory, UploadNotificationIdentifier.doneCategory,
        ])
        for category in categories {
            #expect(!category.hiddenPreviewsBodyPlaceholder.isEmpty)
            #expect(category.hiddenPreviewsBodyPlaceholder == english { L10n.ShareUpload.notificationHiddenPreview })
        }
        #expect(categories.first { $0.identifier == UploadNotificationIdentifier.failedCategory }?.actions.count == 1)
        #expect(categories.first { $0.identifier == UploadNotificationIdentifier.doneCategory }?.actions
            .isEmpty == true)
    }

    // MARK: Posting

    @Test("A finished batch is posted under its batch id, so a retry's result replaces the earlier notification")
    func postsOneRequestPerBatch() {
        let center = RecordingCenter()
        let failures = [FailedUpload(name: TestFile.aPhoto, cause: .network)]

        UploadNotifier.posting(to: center.center).batchFinished(outcome(uploaded: 1, failures: failures))
        UploadNotifier.posting(to: center.center).batchFinished(outcome(uploaded: 2))

        let requests = center.requests
        #expect(requests.map(\.identifier) == [TestUpload.batchID, TestUpload.batchID])
        #expect(requests[0].content.title == L10n.ShareUpload.notificationFailedTitle)
        #expect(requests[0].content.categoryIdentifier == UploadNotificationIdentifier.failedCategory)
        #expect(requests[0].content.subtitle == TestHost.server)
        #expect(requests[0].content.threadIdentifier == TestUpload.accountID)
        #expect(requests[0].content.userInfo[UploadNotificationKey.batchID] as? String == TestUpload.batchID)
        #expect(requests[1].content.title == L10n.ShareUpload.notificationDoneTitle)
        #expect(requests[1].content.body == L10n.ShareUpload.notificationDoneBody(2, Constants.folder))
        #expect(requests[1].content.categoryIdentifier == UploadNotificationIdentifier.doneCategory)
        #expect(center.categorySets.count == 2, "the categories are registered before each post")
    }

    @Test("A retry that could not start says what to do, depending on why")
    func postsTheRetryFailure() {
        let center = RecordingCenter()

        UploadNotifier.postRetryFailed(.nothingToSend, using: center.center)
        UploadNotifier.postRetryFailed(.needsSignIn, using: center.center)

        let requests = center.requests
        #expect(requests.map(\.identifier) == Array(
            repeating: UploadNotificationIdentifier.retryFailureNotification,
            count: 2
        ))
        #expect(requests.map(\.content.title) == [L10n.ShareUpload.retryFailedTitle, L10n.ShareUpload.retryFailedTitle])
        #expect(requests.map(\.content.body) == [
            L10n.ShareUpload.retryFailedBody,
            L10n.ShareUpload.retrySignInBody,
        ])
    }

    // MARK: Delegate

    @Test("Retry restarts the batch, a tap opens the folder, a dismissal does nothing")
    func decisions() {
        let info: [AnyHashable: Any] = [
            UploadNotificationKey.batchID: TestUpload.batchID,
            UploadNotificationKey.accountID: TestUpload.accountID,
            UploadNotificationKey.destination: TestPath.filesDocuments,
        ]
        #expect(
            UploadNotificationHandler.decision(
                actionIdentifier: UploadNotificationIdentifier.retryAction,
                userInfo: info
            )
                == .retry(batchID: TestUpload.batchID)
        )
        #expect(
            UploadNotificationHandler.decision(actionIdentifier: UNNotificationDefaultActionIdentifier, userInfo: info)
                == .open(accountID: TestUpload.accountID, folder: TestPath.filesDocuments)
        )
        #expect(UploadNotificationHandler.decision(
            actionIdentifier: UNNotificationDismissActionIdentifier,
            userInfo: info
        ) == .ignore)
        #expect(UploadNotificationHandler.decision(actionIdentifier: TestValue.other, userInfo: info) == .ignore)
    }

    @Test("A notification posted before folders were included only opens the app")
    func olderNotificationOnlyOpens() {
        let info: [AnyHashable: Any] = [UploadNotificationKey.batchID: TestUpload.batchID]
        #expect(UploadNotificationHandler.decision(
            actionIdentifier: UNNotificationDefaultActionIdentifier,
            userInfo: info
        ) == .ignore)
    }

    @Test("A notification without its batch id is ignored")
    func incompleteUserInfo() {
        #expect(UploadNotificationHandler.decision(
            actionIdentifier: UploadNotificationIdentifier.retryAction,
            userInfo: [:]
        ) == .ignore)
        #expect(UploadNotificationHandler.decision(
            actionIdentifier: UNNotificationDismissActionIdentifier,
            userInfo: [:]
        ) == .ignore)
    }

    // MARK: Permission

    private final class Requests: @unchecked Sendable {
        private let lock = NSLock()
        private var recorded: [UNAuthorizationOptions] = []

        var options: [UNAuthorizationOptions] {
            lock.withLock { recorded }
        }

        func add(_ options: UNAuthorizationOptions) {
            lock.withLock { recorded.append(options) }
        }
    }

    private func authorization(
        status: UNAuthorizationStatus, fullFails: Bool = false, requests: Requests
    ) -> NotificationAuthorization {
        NotificationAuthorization(
            status: { status },
            request: { options in
                requests.add(options)
                if fullFails, !options.contains(.provisional) {
                    throw CocoaError(.featureUnsupported)
                }
                return true
            }
        )
    }

    @Test("Full permission is asked for once, when nothing was asked before")
    func asksFullPermission() async {
        let requests = Requests()
        await UploadNotifier.requestPermission(using: authorization(status: .notDetermined, requests: requests))
        #expect(requests.options == [[.alert, .sound]])
    }

    @Test("An earlier answer, quiet or not, is never asked again", arguments: answeredStatuses)
    func neverAsksTwice(status: UNAuthorizationStatus) async {
        let requests = Requests()
        await UploadNotifier.requestPermission(using: authorization(status: status, requests: requests))
        #expect(requests.options.isEmpty)
    }

    @Test("Where the full prompt cannot be shown the quiet permission is the fallback")
    func provisionalFallback() async {
        let requests = Requests()
        await UploadNotifier.requestPermission(using: authorization(
            status: .notDetermined,
            fullFails: true,
            requests: requests
        ))
        #expect(requests.options == [[.alert, .sound], [.alert, .provisional]])
    }

    @Test("A system completion handler called from a background thread still runs on the main thread")
    func completionRunsOnMain() async {
        let ranOnMain = await withCheckedContinuation { continuation in
            DispatchQueue.global().async {
                MainThreadCompletion { continuation.resume(returning: Thread.isMainThread) }.call()
            }
        }
        #expect(ranOnMain)
    }
}

private enum Constants {
    static let folder = "2026"
}
