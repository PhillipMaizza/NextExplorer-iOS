import CoreModels
import Foundation
import NetworkClient

extension FilesClient {
    mutating func wireUploads(_ service: FilesService) {
        uploadFile = { serverURL, fileURL, fileName, destination, onProgress in
            try await service.uploadFile(
                serverURL: serverURL, fileURL: fileURL, fileName: fileName,
                destination: destination, onProgress: onProgress
            )
        }
        reserveFolderUpload = { serverURL, destination, folderName in
            try await service.reserveFolderUpload(
                serverURL: serverURL, destination: destination, folderName: folderName
            )
        }
    }
}
