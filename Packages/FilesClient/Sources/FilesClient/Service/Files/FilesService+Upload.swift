import CoreModels
import Foundation
import NetworkClient

extension FilesService {
    func uploadFile(
        serverURL: URL,
        fileURL: URL,
        fileName: String,
        destination: String,
        onProgress: @Sendable @escaping (Double) -> Void
    ) async throws {
        let size = (try? Self.fileSize(of: fileURL)) ?? 0
        let fetchSettings = { try? await fetchSystemSettings(serverURL: serverURL).uploads }
        var settings = await uploadSettings.settings(for: serverURL, fetch: fetchSettings)
        let memory = UploadFallbackMemory(serverURL: serverURL)
        func chunked(_ chunkSizeBytes: Int) async throws {
            try await uploadChunked(
                TusJob(
                    serverURL: serverURL, fileURL: fileURL, fileName: fileName,
                    destination: destination, chunkSizeBytes: chunkSizeBytes
                ),
                onProgress: onProgress
            )
        }

        if case let .chunked(chunkSizeBytes) = UploadMode.resolve(settings: settings, rememberedMiB: memory.mebibytes) {
            return try await chunked(chunkSizeBytes)
        }
        do {
            try await uploadDirect(
                serverURL: serverURL, fileURL: fileURL, fileName: fileName,
                destination: destination, onProgress: onProgress
            )
        } catch let error as FilesClientError where error.isPayloadTooLarge {
            settings = await uploadSettings.refresh(for: serverURL, fetch: fetchSettings)
            if let settings, settings.isChunkedEnabled {
                return try await chunked(settings.chunkSizeBytes)
            }
            guard settings?.isChunkedAutoFallback == true,
                  let next = UploadMode.nextFallbackMiB(current: memory.mebibytes, refusedBytes: size)
            else { throw error }
            memory.mebibytes = next
            try await chunked(next * UploadSettings.bytesPerMiB)
        }
    }

    func uploadDirect(
        serverURL: URL,
        fileURL: URL,
        fileName: String,
        destination: String,
        onProgress: @Sendable @escaping (Double) -> Void
    ) async throws {
        let boundary = "Boundary-\(UUID().uuidString)"
        let envelopeURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(SessionScratchLocation.uploadEnvelopePrefix)\(UUID().uuidString).multipart")
        defer { try? FileManager.default.removeItem(at: envelopeURL) }

        let request: URLRequest
        do {
            request = try UploadRequest.make(
                serverURL: serverURL, fileURL: fileURL, fileName: fileName,
                destination: destination, envelopeURL: envelopeURL, boundary: boundary
            )
        } catch {
            throw FilesClientError.decoding(error.localizedDescription)
        }

        let data: Data
        let response: HTTPURLResponse
        do {
            (data, response) = try await networkClient.upload(request, envelopeURL, onProgress)
        } catch {
            throw Self.mapTransportError(error)
        }
        _ = try UploadRequest.decodeResponse(data, response)
    }
}
