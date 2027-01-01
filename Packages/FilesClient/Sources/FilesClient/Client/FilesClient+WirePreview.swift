import CoreModels
import Foundation
import NetworkClient

extension FilesClient {
    mutating func wirePreview(_ service: FilesService) {
        thumbnailURL = { serverURL, path in
            try await service.thumbnailURL(serverURL: serverURL, path: path)
        }
        previewFile = { serverURL, item in
            try await service.previewFile(serverURL: serverURL, item: item)
        }
        previewFileLowPriority = { serverURL, item in
            try await service.previewFileLowPriority(serverURL: serverURL, item: item)
        }
        fetchTextContent = { serverURL, path in
            try await service.fetchTextContent(serverURL: serverURL, path: path)
        }
        saveTextContent = { serverURL, path, content in
            try await service.saveTextContent(serverURL: serverURL, path: path, content: content)
        }
        openOfficeDocument = { serverURL, path, mode, theme in
            try await service.openOfficeDocument(serverURL: serverURL, path: path, mode: mode, theme: theme)
        }
        heartbeatOfficeSession = { serverURL, path, sessionID in
            try await service.heartbeatOfficeSession(serverURL: serverURL, path: path, sessionID: sessionID)
        }
        forceSaveOfficeDocument = { serverURL, path, sessionID, reason in
            try await service.forceSaveOfficeDocument(
                serverURL: serverURL,
                path: path,
                sessionID: sessionID,
                reason: reason
            )
        }
        endOfficeSession = { serverURL, path, sessionID in
            try await service.endOfficeSession(serverURL: serverURL, path: path, sessionID: sessionID)
        }
    }
}
