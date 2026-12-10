import CoreModels
import Foundation
import NetworkClient

extension FilesClient {
    mutating func wireDownloadVersion(_ service: FilesService) {
        downloadVersion = { serverURL, path, versionID, destination in
            try await service.downloadVersion(
                serverURL: serverURL,
                path: path,
                versionID: versionID,
                to: destination
            )
        }
        copyVersion = { serverURL, path, versionID, destination in
            try await service.copyVersion(
                serverURL: serverURL,
                path: path,
                versionID: versionID,
                destination: destination
            )
        }
        replaceWithVersion = { serverURL, path, versionID, target in
            try await service.replaceWithVersion(
                serverURL: serverURL, path: path, versionID: versionID, target: target
            )
        }
        updateVersion = { serverURL, path, versionID, label, pinned in
            try await service.updateVersion(
                serverURL: serverURL,
                path: path,
                versionID: versionID,
                label: label,
                pinned: pinned
            )
        }
        deleteVersions = { serverURL, path, ids, all in
            try await service.deleteVersions(serverURL: serverURL, path: path, ids: ids, all: all)
        }
    }

    mutating func wireThumbnailURL(_ service: FilesService) {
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

    mutating func wireExtractZip(_ service: FilesService) {
        extractZip = { serverURL, item, password in
            try await service.extractZip(serverURL: serverURL, item: item, password: password)
        }
        extractZipHere = { serverURL, item, password in
            try await service.extractZipHere(serverURL: serverURL, item: item, password: password)
        }
        listArchive = { serverURL, archive, inside in
            try await service.listArchive(serverURL: serverURL, archive: archive, inside: inside)
        }
        downloadArchiveEntry = { serverURL, archive, entryPath in
            try await service.downloadArchiveEntry(serverURL: serverURL, archive: archive, entryPath: entryPath)
        }
        extractArchiveEntries = { serverURL, archive, entryPaths in
            try await service.extractArchiveEntries(serverURL: serverURL, archive: archive, entryPaths: entryPaths)
        }
        downloadRawFile = { serverURL, item in
            try await service.downloadRawFile(serverURL: serverURL, item: item)
        }
        downloadRawFileLowPriority = { serverURL, item in
            try await service.downloadRawFile(serverURL: serverURL, item: item, lowPriority: true)
        }
        offlineDownloadFile = { serverURL, item, onProgress in
            try await service.offlineDownloadFile(
                serverURL: serverURL, item: item, onProgress: onProgress
            )
        }
        downloadItem = { serverURL, item, onProgress in
            try await service.downloadItem(serverURL: serverURL, item: item, onProgress: onProgress)
        }
        downloadArchive = { serverURL, items, basePath, onProgress in
            try await service.downloadArchive(
                serverURL: serverURL, items: items, basePath: basePath, onProgress: onProgress
            )
        }
    }
}
