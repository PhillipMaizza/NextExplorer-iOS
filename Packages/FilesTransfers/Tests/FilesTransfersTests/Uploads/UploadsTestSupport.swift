import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSettings
import FilesSupport
import FilesSupportTestSupport
@testable import FilesTransfers
import Foundation
import Localization
import Testing
import TestUtils

struct UploadsUploadCall: Equatable, Sendable {
    let fileURL: URL
    let fileName: String
    let destination: String
}

@MainActor
protocol UploadsTestSupport {
    var uploadCalls: LockIsolated<[UploadsUploadCall]> { get }
    var discarded: LockIsolated<[URL]> { get }
    var sweeps: LockIsolated<Int> { get }
}

extension UploadsTestSupport {
    typealias Store = TestStoreOf<UploadsFeature>
    typealias State = UploadsFeature.State
    typealias Job = UploadsFeature.UploadJob

    typealias UploadCall = UploadsUploadCall

    var serverURL: URL {
        SettingsTestSupport.serverURL
    }

    var now: Date {
        MockDate.date
    }

    nonisolated func pending(
        _ name: String, _ id: Int, destination: String = TestFolder.inbox, size: Int64? = nil
    ) -> PendingUpload {
        PendingUpload(
            id: UUID(id),
            fileURL: URL(fileURLWithPath: "/staging/\(name)"),
            fileName: name,
            destination: destination,
            size: size
        )
    }

    nonisolated func fileURL(_ name: String) -> URL {
        URL(fileURLWithPath: "/staging/\(name)")
    }

    nonisolated func job(
        _ name: String, _ id: Int, _ status: TransferJobStatus,
        destination: String = TestFolder.inbox, autoRetryCount: Int = 0,
        startedAt: Date? = nil, size: Int64? = nil
    ) -> Job {
        Job(
            upload: pending(name, id, destination: destination, size: size),
            progress: status == .completed ? 1 : 0,
            status: status,
            startedAt: startedAt,
            lastProgressAt: startedAt,
            autoRetryCount: autoRetryCount
        )
    }

    nonisolated func summary(
        uploaded: Int, failed: Int, lastDestination: String?, changedPaths: Set<String>
    ) -> UploadsFeature.FinishSummary {
        UploadsFeature.FinishSummary(
            uploadedCount: uploaded, failedCount: failed,
            lastDestination: lastDestination, changedPaths: changedPaths
        )
    }

    func state(_ jobs: [Job] = []) -> State {
        var state = State(serverURL: serverURL)
        state.jobs = IdentifiedArray(uniqueElements: jobs)
        return state
    }

    func makeStore(
        _ state: State,
        isSourcePresent: Bool = true,
        clock: any Clock<Duration> = RecordingClock(),
        upload: @escaping @Sendable (UploadCall, @Sendable (Double) -> Void) async throws -> Void = { _, _ in }
    ) -> Store {
        let uploadCalls = uploadCalls
        let discarded = discarded
        let sweeps = sweeps
        let date = now
        return TestStore(initialState: state) {
            UploadsFeature()
        } withDependencies: {
            $0.date = .constant(date)
            $0.continuousClock = clock
            $0.filesClient.uploadFile = { _, url, name, destination, progress in
                let call = UploadCall(fileURL: url, fileName: name, destination: destination)
                uploadCalls.withValue { $0.append(call) }
                return try await upload(call, progress)
            }
            $0.uploadStaging = UploadStagingClient(
                stageDocuments: { _ in AsyncStream<PickedFile> { $0.finish() } },
                stagePhotos: { _ in AsyncStream<PickedFile> { $0.finish() } },
                stageCameraCapture: { _ in nil },
                discard: { urls in discarded.withValue { $0.append(contentsOf: urls) } },
                sweepStale: { sweeps.withValue { $0 += 1 } },
                sourceExists: { _ in isSourcePresent }
            )
        }
    }

    func markUploading(_ state: inout State, _ id: Int) {
        state.jobs[id: UUID(id)]?.status = .running
        state.jobs[id: UUID(id)]?.startedAt = now
        state.jobs[id: UUID(id)]?.lastProgressAt = now
    }

    func markCompleted(_ state: inout State, _ id: Int) {
        state.jobs[id: UUID(id)]?.status = .completed
        state.jobs[id: UUID(id)]?.progress = 1
    }

    func markFailed(_ state: inout State, _ id: Int, _ message: String, isTransportFailure: Bool = false) {
        state.jobs[id: UUID(id)]?.status = isTransportFailure ? .interrupted(message) : .failed(message)
    }
}
