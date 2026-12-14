import CoreModels
import Foundation
import NetworkClient

extension FilesClient {
    mutating func wireDownloads(_ service: FilesService) {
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
        flushDownloadConnections = { await service.networkClient.flushDownloadConnections() }
    }
}
