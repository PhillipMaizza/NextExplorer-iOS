import CoreModels
import Foundation
import NetworkClient
import NXTFoundation

extension FilesService {
    private enum TusConstants {
        static let maxRetries = 3
        static let maxRestarts = 1
        static let retryBaseMilliseconds = 500
        static let retryCapMilliseconds = 4000
        static let copyBlockBytes = ByteSize.mebibyte
        static let tusFilePrefix = "\(SessionScratchLocation.uploadEnvelopePrefix)tus-"
        static let maxPlainMessageBytes = 300
    }

    struct TusJob {
        let serverURL: URL
        let fileURL: URL
        let fileName: String
        let destination: String
        let chunkSizeBytes: Int
    }

    private struct TusPiece {
        let offset: Int
        let length: Int
        let totalSize: Int
    }

    private enum TusFailure: Error {
        /// The server no longer has the upload (expired or never kept): start it again.
        case gone
        /// Worth another attempt from the offset the server reports.
        case retryable(FilesClientError)
        case pieceTooLarge(FilesClientError)
    }

    func uploadChunked(_ job: TusJob, onProgress: @Sendable @escaping (Double) -> Void) async throws {
        var restarts = 0
        while true {
            do {
                try await runTusUpload(job, onProgress: onProgress)
                return
            } catch TusFailure.gone {
                restarts += 1
                guard restarts <= TusConstants.maxRestarts else {
                    throw FilesClientError.server(statusCode: HTTPStatus.notFound.rawValue)
                }
            }
        }
    }

    private func runTusUpload(_ job: TusJob, onProgress: @Sendable @escaping (Double) -> Void) async throws {
        let size = try Self.fileSize(of: job.fileURL)
        let memory = try TusResumeMemory(
            serverURL: job.serverURL, scope: activeScope(), destination: job.destination, fileName: job.fileName,
            fingerprint: TusResumeMemory.fingerprint(of: job.fileURL, size: size)
        )
        let resume = memory.claim() ? memory : nil
        defer { resume?.release() }
        var offset = 0
        let uploadURL: URL
        if let saved = resume?.uploadURL, let savedOffset = try await resumableOffset(of: saved, within: size) {
            uploadURL = saved
            offset = savedOffset
        } else {
            try Task.checkCancellation()
            uploadURL = try await createTusUpload(
                serverURL: job.serverURL, size: size, fileName: job.fileName, destination: job.destination
            )
            resume?.uploadURL = uploadURL
        }
        do {
            try await sendTusPieces(job, uploadURL: uploadURL, from: offset, size: size, onProgress: onProgress)
            resume?.uploadURL = nil
            onProgress(1)
        } catch {
            if !Self.isTransient(error) {
                resume?.uploadURL = nil
            }
            if Task.isCancelled || error is CancellationError {
                let request = TusUpload.deleteRequest(uploadURL: uploadURL)
                let service = self
                Task.detached { _ = try? await service.performSend(request) }
            }
            throw error
        }
    }

    private func resumableOffset(of uploadURL: URL, within size: Int) async throws -> Int? {
        do {
            let offset = try await tusOffset(uploadURL: uploadURL)
            return offset <= size ? offset : nil
        } catch TusFailure.gone {
            return nil
        }
    }

    private func sendTusPieces(
        _ job: TusJob, uploadURL: URL, from start: Int, size: Int, onProgress: @Sendable @escaping (Double) -> Void
    ) async throws {
        var offset = start
        var failures = 0
        var pieceBytes = job.chunkSizeBytes
        while offset < size {
            let piece = TusPiece(offset: offset, length: min(pieceBytes, size - offset), totalSize: size)
            do {
                offset = try await sendTusChunk(
                    uploadURL: uploadURL, fileURL: job.fileURL, piece: piece, onProgress: onProgress
                )
                failures = 0
            } catch let TusFailure.retryable(error) {
                offset = try await offsetAfterFailure(error, uploadURL: uploadURL, failures: &failures)
            } catch let TusFailure.pieceTooLarge(error) {
                guard let smaller = UploadMode.fallbackLadderMiB
                    .first(where: { $0 * UploadSettings.bytesPerMiB < piece.length })
                else { throw error }
                pieceBytes = smaller * UploadSettings.bytesPerMiB
            }
        }
    }

    private func offsetAfterFailure(
        _ failure: FilesClientError, uploadURL: URL, failures: inout Int
    ) async throws -> Int {
        var failure = failure
        while true {
            failures += 1
            guard failures <= TusConstants.maxRetries else { throw failure }
            try await clock.sleep(for: Self.tusRetryDelay(afterFailure: failures))
            do {
                return try await tusOffset(uploadURL: uploadURL)
            } catch let error as FilesClientError where Self.isTransient(error) || Self.isServerHiccup(error) {
                failure = error
            }
        }
    }

    /// Doubles from half a second so a proxy restart or a Wi-Fi handover is outlasted instead of
    /// spending every retry in the same instant; no jitter because one client talks to one server.
    static func tusRetryDelay(afterFailure failures: Int) -> Duration {
        .milliseconds(min(TusConstants.retryBaseMilliseconds << (failures - 1), TusConstants.retryCapMilliseconds))
    }

    private func createTusUpload(
        serverURL: URL,
        size: Int,
        fileName: String,
        destination: String
    ) async throws -> URL {
        let request: URLRequest
        do {
            request = try TusUpload.createRequest(
                serverURL: serverURL, length: size, fileName: fileName, destination: destination
            )
        } catch {
            throw FilesClientError.decoding(error.localizedDescription)
        }
        let (data, response) = try await performSend(request)
        guard response.statusCode == HTTPStatus.created else { throw Self.tusFailure(data, response) }
        let location = response.value(forHTTPHeaderField: TusUpload.Header.location)
        guard let url = TusUpload.uploadURL(serverURL: serverURL, location: location) else {
            throw FilesClientError.decoding(TusUpload.Header.location)
        }
        return url
    }

    /// Uploads `piece.length` bytes starting at `piece.offset` and returns the offset the server now holds.
    private func sendTusChunk(
        uploadURL: URL,
        fileURL: URL,
        piece: TusPiece,
        onProgress: @Sendable @escaping (Double) -> Void
    ) async throws -> Int {
        let chunkURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(TusConstants.tusFilePrefix)\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: chunkURL) }
        do {
            try Self.copyBytes(from: fileURL, offset: piece.offset, length: piece.length, to: chunkURL)
        } catch {
            throw FilesClientError.decoding(error.localizedDescription)
        }

        let data: Data
        let response: HTTPURLResponse
        do {
            (data, response) = try await networkClient.upload(
                TusUpload.patchRequest(uploadURL: uploadURL, offset: piece.offset),
                chunkURL
            ) { fraction in
                onProgress((Double(piece.offset) + fraction * Double(piece.length)) / Double(piece.totalSize))
            }
        } catch {
            let mapped = Self.mapTransportError(error)
            if case .network = mapped, !Task.isCancelled {
                throw TusFailure.retryable(mapped)
            }
            if case .timedOut = mapped {
                throw TusFailure.retryable(mapped)
            }
            throw mapped
        }
        return try Self.tusNextOffset(after: piece.offset, data: data, response: response)
    }

    private static func tusNextOffset(after offset: Int, data: Data, response: HTTPURLResponse) throws -> Int {
        switch response.statusCode {
        case HTTPStatus.noContent, HTTPStatus.ok:
            guard let next = TusUpload.offset(of: response), next > offset else {
                throw FilesClientError.decoding(TusUpload.Header.uploadOffset)
            }
            return next
        case HTTPStatus.notFound, HTTPStatus.gone:
            throw TusFailure.gone
        case HTTPStatus.payloadTooLarge:
            throw TusFailure.pieceTooLarge(tusFailure(data, response))
        case HTTPStatus.conflict:
            throw TusFailure.retryable(tusFailure(data, response))
        default:
            let failure = tusFailure(data, response)
            // A finalize refusal says a retry cannot help; any other 5xx may be a proxy hiccup.
            let isFinalizeRefusal = TusUpload.finalizeError(of: response) != nil
            if HTTPStatus.serverError ~= response.statusCode,
               response.statusCode != HTTPStatus.insufficientStorage, !isFinalizeRefusal
            {
                throw TusFailure.retryable(failure)
            }
            throw failure
        }
    }

    private func tusOffset(uploadURL: URL) async throws -> Int {
        let (data, response) = try await performSend(TusUpload.headRequest(uploadURL: uploadURL))
        switch response.statusCode {
        case HTTPStatus.ok:
            guard let offset = TusUpload.offset(of: response) else {
                throw FilesClientError.decoding(TusUpload.Header.uploadOffset)
            }
            return offset
        case HTTPStatus.notFound, HTTPStatus.gone:
            throw TusFailure.gone
        default:
            throw Self.tusFailure(data, response)
        }
    }

    /// A refusal in the server's own words: the finalize header, else a short plain text body
    /// (tus answers in text, not the JSON the rest of the API uses).
    private static func tusFailure(_ data: Data, _ response: HTTPURLResponse) -> FilesClientError {
        if let message = TusUpload.finalizeError(of: response) {
            return .serverMessage(statusCode: response.statusCode, message: message)
        }
        do {
            try validateReportingMessage(data, response)
        } catch let error as FilesClientError {
            if case .server = error, let text = plainMessage(data) {
                return .serverMessage(statusCode: response.statusCode, message: text)
            }
            return error
        } catch {
            return .server(statusCode: response.statusCode)
        }
        return .server(statusCode: response.statusCode)
    }

    private static func plainMessage(_ data: Data) -> String? {
        guard data.count <= TusConstants.maxPlainMessageBytes,
              let text = String(data: data, encoding: .utf8)?.trimmed,
              !text.isEmpty, !text.hasPrefix("{"), !text.hasPrefix("<")
        else { return nil }
        return text
    }

    private static func isTransient(_ error: any Error) -> Bool {
        guard !Task.isCancelled, let error = error as? FilesClientError else { return false }
        switch error {
        case .network, .timedOut: return true
        default: return false
        }
    }

    private static func isServerHiccup(_ error: FilesClientError) -> Bool {
        switch error {
        case let .server(statusCode), let .serverMessage(statusCode, _):
            HTTPStatus.serverError ~= statusCode && statusCode != HTTPStatus.insufficientStorage
        default:
            false
        }
    }

    static func fileSize(of url: URL) throws -> Int {
        do {
            let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
            return (attributes[.size] as? NSNumber)?.intValue ?? 0
        } catch {
            throw FilesClientError.decoding(error.localizedDescription)
        }
    }

    /// Copies a byte range in small blocks so a large chunk never sits in memory whole.
    private static func copyBytes(from source: URL, offset: Int, length: Int, to destination: URL) throws {
        FileManager.default.createFile(atPath: destination.path, contents: nil)
        let output = try FileHandle(forWritingTo: destination)
        defer { try? output.close() }
        let input = try FileHandle(forReadingFrom: source)
        defer { try? input.close() }
        try input.seek(toOffset: UInt64(offset))
        var remaining = length
        while remaining > 0 {
            let more = try autoreleasepool {
                guard let block = try input.read(upToCount: min(TusConstants.copyBlockBytes, remaining)),
                      !block.isEmpty
                else { return false }
                try output.write(contentsOf: block)
                remaining -= block.count
                return true
            }
            if !more {
                break
            }
        }
    }
}
