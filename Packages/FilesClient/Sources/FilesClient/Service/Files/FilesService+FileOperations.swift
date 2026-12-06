import CoreModels
import Foundation
import NetworkClient

private enum Constants {
    /// The Mac's delete alert waits for the delete check; a slow server gets the alert's safe wording
    /// instead of a Delete key that seems to do nothing.
    static let deleteImpactMacTimeout: TimeInterval = 3
}

extension FilesService {
    /// `POST /api/files/rename`, confirmed against `backend/src/routes/files/rename.js`:
    /// `path` is the item's *parent* directory, `name` its current name: matching `FileItem`'s
    /// own `path`/`name` fields exactly, so the whole item can be forwarded unchanged.
    func renameItem(serverURL: URL, item: FileItem, newName: String) async throws -> FileItem {
        let scope = activeScope()
        let url = serverURL.appendingPathComponent(APIPath.filesRename)
        let request = try Self.jsonRequest(
            url: url,
            method: .post,
            isMutation: true,
            body: RenameItemBody(path: item.path, name: item.name, newName: newName)
        )
        let envelope = try await sendReportingMessage(request, decoding: RenameItemEnvelope.self)
        textEditorETags.forget(scope: scope, serverURL: serverURL, path: item.id)
        return envelope.item
    }

    /// `POST /api/files/folder`, confirmed against `backend/src/routes/files/folder.js`: `path`
    /// is the parent directory's relative path (the server 400s an empty one), `name` the new
    /// folder's name. Responds 201 `{ item }` with the created folder, its name possibly
    /// suffixed on a collision.
    func createFolder(serverURL: URL, path: String, name: String) async throws -> FileItem {
        let url = serverURL.appendingPathComponent(APIPath.filesFolder)
        // The long budget: a NAS waking its disks can take longer than the interactive one, and a
        // timeout read as offline would invite a retry that creates a second, renamed folder.
        let request = try Self.jsonRequest(
            url: url,
            method: .post,
            isMutation: true,
            body: CreateFolderBody(path: path, name: name)
        )
        let envelope = try await sendReportingMessage(request, decoding: CreateFolderEnvelope.self)
        return envelope.item
    }

    func createFile(serverURL: URL, path: String, name: String) async throws -> FileItem {
        let url = serverURL.appendingPathComponent(APIPath.filesFile)
        let request = try Self.jsonRequest(
            url: url,
            method: .post,
            isMutation: true,
            body: CreateFolderBody(path: path, name: name)
        )
        let envelope = try await sendReportingMessage(request, decoding: CreateFolderEnvelope.self)
        return envelope.item
    }

    /// `POST /api/editor` / `PUT /api/editor`, confirmed against `backend/src/routes/editor.js`:
    /// the real text view/edit path for anything `GET /api/preview` won't serve (415s on
    /// everything outside images/RAW/video/audio/pdf): plain text, markdown, code, config
    /// files. The server itself enforces a size cap (1MB default) and sniffs for binary
    /// content, surfacing either as a plain validation error this maps to `.server(statusCode:)`.
    func fetchTextContent(serverURL: URL, path: String) async throws -> String {
        let scope = activeScope()
        do {
            return try await fetchTextContentFromServer(serverURL: serverURL, path: path)
        } catch let error as FilesClientError where error == .offline {
            if let offlineURL = OfflineCache.localURL(forPath: path, scope: scope),
               let text = Self.offlineEditorText(at: offlineURL)
            {
                // The pinned copy can be older than the server's file and carries no version, so its
                // first save must ask before overwriting: a tag the server can never match makes the
                // save's check report a conflict, with Overwrite and Reload to choose from.
                textEditorETags.set(Self.offlineCopyETag, for: Self.editorKey(scope, serverURL, path))
                return text
            }
            throw error
        }
    }

    private enum EditorQuery {
        static let pathName = "path"
        /// Everything outside the unreserved characters and the path separator is percent encoded, so
        /// `+`, `&`, `#`, `%` and spaces survive: `URLQueryItem` leaves `+` and `&` as they are.
        static let allowedPathCharacters = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~/"))
    }

    private enum EditorPreflight {
        static let notModifiedStatus = 304
        /// Answers the shared validation turns into their own errors instead of a conflict prompt.
        static let reportedStatuses: Set<Int> = [401, 403, 429]
    }

    private func fetchTextContentFromServer(serverURL: URL, path: String) async throws -> String {
        let key = Self.editorKey(activeScope(), serverURL, path)
        let url = serverURL.appendingPathComponent(APIPath.editor)
        let request = try Self.jsonRequest(url: url, method: .post, body: EditorPathBody(path: path))
        let (data, response) = try await performSend(request)
        try Self.validateReportingMessage(data, response)
        let envelope: EditorContentEnvelope
        do {
            envelope = try Self.makeDecoder().decode(EditorContentEnvelope.self, from: data)
        } catch {
            throw FilesClientError.decoding(error.localizedDescription)
        }
        textEditorETags.set(response.value(forHTTPHeaderField: HTTPHeaderField.etag), for: key)
        return envelope.content
    }

    /// `PUT /api/editor` has no `If Match` precondition (`backend/src/routes/editor.js` writes
    /// whatever it is given, keeping the replaced state as a version). The read, by POST or GET, carries
    /// the same ETag (`textFileEtag` through `sendTextFile`) and a GET or HEAD answers 304 to
    /// `If None Match`, so just before the write a HEAD revalidates the file against the ETag the editor
    /// opened it with, without downloading the body. A change, a missing file or an answer that cannot
    /// confirm the file is unchanged throws `.changedOnServer` once and forgets the ETag, so the next
    /// save of the same text is the user's deliberate overwrite. A successful save stores the ETag the
    /// PUT answers with (only present when the file at the path is the one just written), which
    /// protects the following save; without one the next save is unprotected.
    func saveTextContent(serverURL: URL, path: String, content: String) async throws {
        let key = Self.editorKey(activeScope(), serverURL, path)
        if let knownETag = textEditorETags.etag(for: key),
           try await hasChangedOnServer(serverURL: serverURL, path: path, knownETag: knownETag)
        {
            textEditorETags.set(nil, for: key)
            throw FilesClientError.changedOnServer
        }
        let url = serverURL.appendingPathComponent(APIPath.editor)
        let request = try Self.jsonRequest(
            url: url,
            method: .put,
            isMutation: true,
            body: EditorSaveBody(path: path, content: content)
        )
        let (data, response) = try await performSend(request)
        try Self.validateReportingMessage(data, response)
        textEditorETags.set(response.value(forHTTPHeaderField: HTTPHeaderField.etag), for: key)
    }

    /// Whether the file may no longer be the one the editor opened. The conditional HEAD answers 304
    /// for an unchanged file; 200 means it differs, 404 that it was deleted or renamed, and any other
    /// 4xx (the backend runs `readTextFile` on a HEAD, so a file that grew past the editor cap or turned
    /// binary answers 4xx) cannot confirm anything, so none of them may be overwritten blindly. Auth,
    /// rate limit and server errors surface as themselves.
    private func hasChangedOnServer(serverURL: URL, path: String, knownETag: String) async throws -> Bool {
        guard var components = URLComponents(
            url: serverURL.appendingPathComponent(APIPath.editor), resolvingAgainstBaseURL: false
        ), let encodedPath = path.addingPercentEncoding(withAllowedCharacters: EditorQuery.allowedPathCharacters)
        else { return false }
        components.percentEncodedQueryItems = [URLQueryItem(name: EditorQuery.pathName, value: encodedPath)]
        guard let url = components.url else { return false }
        var request = Self.makeRequest(url: url, method: .head)
        request.setValue(knownETag, forHTTPHeaderField: HTTPHeaderField.ifNoneMatch)
        let (_, response) = try await performSend(request)
        let status = response.statusCode
        if status == EditorPreflight.notModifiedStatus {
            return false
        }
        if HTTPStatus.success.contains(status) {
            return true
        }
        if HTTPStatus.clientError.contains(status), !EditorPreflight.reportedStatuses.contains(status) {
            return true
        }
        try Self.validate(response)
        return true
    }

    private static func editorKey(_ scope: String, _ serverURL: URL, _ path: String) -> String {
        TextEditorETagStore.key(scope: scope, serverURL: serverURL, path: path)
    }

    /// `POST /api/files/zip/extract`, confirmed against `backend/src/routes/zip.js`: unpacks
    /// the archive into a *new* sibling folder (named after the zip, deduped if taken) and
    /// returns that folder as an item: there's no listing only or peek inside endpoint, and only
    /// `.zip` is supported server side (`.rar`/`.7z`/etc. 415 with "Only .zip archives...").
    func extractZip(serverURL: URL, item: FileItem, password: String?) async throws -> FileItem {
        let url = serverURL.appendingPathComponent(APIPath.zipExtract)
        let request = try Self.jsonRequest(
            url: url,
            method: .post,
            isMutation: true,
            body: ExtractZipBody(path: item.id, password: password)
        )
        let envelope = try await sendStreamedOperation(request, decoding: ExtractZipEnvelope.self)
        return envelope.item
    }

    func extractZipHere(serverURL: URL, item: FileItem, password: String?) async throws -> [FileItem] {
        let url = serverURL.appendingPathComponent(APIPath.zipExtract)
        let request = try Self.jsonRequest(
            url: url,
            method: .post,
            isMutation: true,
            body: ExtractZipBody(path: item.id, destination: .current, password: password)
        )
        return try await sendStreamedOperation(request, decoding: ExtractZipHereEnvelope.self).items
    }

    func reserveFolderUpload(serverURL: URL, destination: String, folderName: String) async throws -> String {
        let url = serverURL.appendingPathComponent(APIPath.uploadFolderSession)
        var request = Self.makeRequest(url: url, method: .post, isMutation: true)
        request.setJSONContentType()
        do {
            request.httpBody = try JSONEncoder().encode(FolderUploadBody(uploadTo: destination, sourceRoot: folderName))
        } catch {
            throw FilesClientError.decoding(error.localizedDescription)
        }
        return try await send(request, decoding: FolderUploadEnvelope.self).targetRoot
    }

    /// `POST /api/files/zip/compress`, confirmed against `backend/src/routes/zip.js`: zips the
    /// items (files or directories, all from one folder) into a new archive in that folder,
    /// auto naming it from the source (`defaultZipNameForItems`) when `name` is omitted.
    func compressItems(serverURL: URL, items: [FileItem]) async throws -> FileItem {
        let url = serverURL.appendingPathComponent(APIPath.zipCompress)
        var request = Self.makeRequest(url: url, method: .post, isMutation: true)
        request.setJSONContentType()
        do {
            let body = CompressItemBody(
                items: items.map { CompressItemBody.Item(name: $0.name, path: $0.path) },
                destination: items.first?.path ?? ""
            )
            request.httpBody = try JSONEncoder().encode(body)
        } catch {
            throw FilesClientError.decoding(error.localizedDescription)
        }
        let envelope = try await sendStreamedOperation(request, decoding: CompressItemEnvelope.self)
        return envelope.item
    }

    /// `POST /api/files/delete-impact`, confirmed against `backend/src/routes/files/delete.js`
    /// and `fileTransferService.getDeleteImpact`: same `{path, name, kind}` item shape as the
    /// delete itself, answering with the count of share links that deleting those items would
    /// break. Used to warn before the fact; the delete still enforces regardless.
    func deleteImpact(serverURL: URL, items: [FileItem]) async throws -> DeleteImpact {
        let url = serverURL.appendingPathComponent(APIPath.filesDeleteImpact)
        var request = Self.makeRequest(url: url, method: .post)
        #if os(macOS)
            request.timeoutInterval = Constants.deleteImpactMacTimeout
        #endif
        request.setJSONContentType()
        do {
            let body = DeleteItemsBody(items: items.map { DeleteItemsBody.Item(
                path: $0.path,
                name: $0.name,
                kind: $0.kind
            ) })
            request.httpBody = try JSONEncoder().encode(body)
        } catch {
            throw FilesClientError.decoding(error.localizedDescription)
        }
        return try await send(request, decoding: DeleteImpact.self)
    }

    /// `DELETE /api/files`, confirmed against `backend/src/routes/files/delete.js` and
    /// `fileTransferService.deleteItems`: each item is `{path, name}`; again exactly `FileItem`'s own
    /// fields, `kind` included as the server's fallback for already missing items. On a server with a
    /// trash the items go there unless `permanent`; the answer says, per item, where each went.
    /// With `onProgress` the call goes to the streamed delete route instead (`APIPath.filesDeleteStream`): same body,
    /// and the
    /// `done` line carries the same answer while `progress` lines report `percent` as items finish.
    func deleteItems(
        serverURL: URL, items: [FileItem], permanent: Bool, onProgress: (@Sendable (Double) -> Void)? = nil
    ) async throws -> DeleteOutcome {
        let scope = activeScope()
        let streamed = onProgress != nil
        let url = serverURL.appendingPathComponent(streamed ? APIPath.filesDeleteStream : APIPath.files)
        var request = Self.makeRequest(url: url, method: streamed ? .post : .delete, isMutation: true)
        request.setJSONContentType()
        do {
            let body = DeleteItemsBody(
                items: items.map { DeleteItemsBody.Item(
                    path: $0.path,
                    name: $0.name,
                    kind: $0.kind
                ) },
                isPermanent: permanent ? true : nil
            )
            request.httpBody = try JSONEncoder().encode(body)
        } catch {
            throw FilesClientError.decoding(error.localizedDescription)
        }
        let outcome: DeleteOutcome
        if let onProgress {
            do {
                outcome = try await sendStreamedOperation(request, decoding: DeleteOutcome.self, onProgress: onProgress)
            } catch FilesClientError.server(statusCode: HTTPStatus.notFound), FilesClientError.serverMessage(
                statusCode: HTTPStatus.notFound,
                _
            ) {
                // A server older than the stream route: the plain delete does the same work.
                return try await deleteItems(serverURL: serverURL, items: items, permanent: permanent)
            }
        } else {
            let (data, response) = try await performSend(request)
            try Self.validate(response)
            outcome = (try? Self.makeDecoder().decode(DeleteOutcome.self, from: data)) ?? DeleteOutcome()
        }
        let kept = Set(outcome.kept(of: items).map(\.id))
        for item in items where !kept.contains(item.id) {
            textEditorETags.forget(scope: scope, serverURL: serverURL, path: item.id)
        }
        return outcome
    }

    /// `POST /api/files/copy` and `POST /api/files/move`, confirmed against
    /// `backend/src/routes/files/transfer.js` and `services/fileTransferService.js`:
    /// `{ items: [{ path, name }], destination }`; `path`/`name` are `FileItem`'s own fields,
    /// same as rename/delete. Name collisions in the destination are resolved server side
    /// (`findAvailableName`). A validation failure (empty destination, source missing, a
    /// folder moved into itself) comes back with a message worth surfacing verbatim. Once the
    /// transfer starts the answer is a progress stream whose `done` line carries the result.
    func transferItems(
        serverURL: URL, items: [FileItem], destination: String, operation: TransferOperation,
        onProgress: (@Sendable (Double) -> Void)? = nil
    ) async throws -> TransferResult {
        let scope = activeScope()
        let endpoint = operation == .copy ? APIPath.filesCopy : APIPath.filesMove
        let url = serverURL.appendingPathComponent(endpoint)
        var request = Self.makeRequest(url: url, method: .post, isMutation: true)
        request.setJSONContentType()
        do {
            let body = TransferItemsBody(
                items: items.map { TransferItemsBody.Item(path: $0.path, name: $0.name) },
                destination: destination
            )
            request.httpBody = try JSONEncoder().encode(body)
        } catch {
            throw FilesClientError.decoding(error.localizedDescription)
        }
        let result = try await sendStreamedOperation(request, decoding: TransferResult.self, onProgress: onProgress)
        if operation == .move {
            for item in items {
                textEditorETags.forget(scope: scope, serverURL: serverURL, path: item.id)
            }
        }
        return result
    }

    /// `GET /api/files/recent-destinations`: the folders this user last moved or copied into,
    /// newest first, `{ items: [path] }`. The server has already dropped any it can no longer reach.
    func recentDestinations(serverURL: URL) async throws -> [String] {
        let url = serverURL.appendingPathComponent(APIPath.filesRecentDestinations)
        let request = Self.makeRequest(url: url, method: .get)
        return try await send(request, decoding: RecentDestinationsEnvelope.self).items
    }
}
