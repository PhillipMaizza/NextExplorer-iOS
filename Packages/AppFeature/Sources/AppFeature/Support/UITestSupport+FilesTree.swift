#if DEBUG
    import ComposableArchitecture
    import CoreModels
    import FilesClient
    import Foundation
    import NetworkClient

    extension UITestSupport {
        static func installTreeMocks(into client: inout FilesClient, scenario: Scenario) {
            installAccountMocks(into: &client)
            installShareMocks(into: &client)
            installFavoriteMocks(into: &client, now: Date())
            installAdminMocks(into: &client, now: Date())
            let store = scenario == .gallery
                ? MockFileTree(seed: ["": galleryRoot, galleryFolderName: galleryItems])
                : MockFileTree(seed: MockBrowseTree.seed(now: Date()), trash: MockBrowseTree.trash(now: Date()))
            if scenario == .gallery {
                installGalleryFiles(into: &client)
            } else {
                installPreviewFiles(into: &client)
            }
            client.browse = { _, path in
                BrowseResult(
                    items: store.list(path),
                    access: MockBrowseTree.access(for: path),
                    path: path,
                    shareInfo: MockBrowseTree.shareInfo(for: path)
                )
            }
            installTreeEditMocks(into: &client, store: store, scenario: scenario)
            installTreeTrashMocks(into: &client, store: store)
            installTreeTransferMocks(into: &client, store: store, scenario: scenario)
            installTreeInfoMocks(into: &client, store: store)
        }

        private static func installTreeEditMocks(
            into client: inout FilesClient,
            store: MockFileTree,
            scenario: Scenario
        ) {
            client.createFolder = { _, path, name in
                if name == UITestFixture.failingFolderName {
                    throw FilesClientError.network(injectedFailure)
                }
                return store.createFolder(in: path, named: name)
            }
            client.renameItem = { _, item, newName in store.rename(item, to: newName) }
            client.createFile = { _, path, name in store.addFile(named: name, size: 0, in: path) }
            client.uploadFile = { _, fileURL, fileName, destination, onProgress in
                if fileName.hasPrefix(UITestFixture.failingFolderName) {
                    throw FilesClientError.network(injectedFailure)
                }
                for step in 1 ... uploadSteps {
                    try await Task.sleep(for: uploadStepDelay)
                    onProgress(Double(step) / Double(uploadSteps))
                }
                let size = (try? fileURL.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? .zero
                store.addFile(named: fileName, size: Int64(size), in: destination)
            }
            client.deleteItems = { _, items, permanent, onProgress in
                guard scenario == .slowOperations else { return store.delete(items, permanent: permanent) }
                onProgress?(heldProgress)
                try await Task.sleep(for: .seconds(heldSeconds))
                return store.delete(items, permanent: permanent)
            }
            client.deleteImpact = { _, items in
                DeleteImpact(shareCount: 0, trash: DeleteImpact.TrashPlan(
                    isEnabled: true,
                    retentionDays: trashRetentionDays,
                    items: items.map { DeleteImpact.Disposition(path: $0.id, isTrashBound: true) }
                ))
            }
        }

        private static func installTreeTrashMocks(into client: inout FilesClient, store: MockFileTree) {
            client.serverFeatures = { _ in
                ServerFeatures(
                    isUserVolumesEnabled: true,
                    isVolumeUsageEnabled: true,
                    isSearchIndexEnabled: true,
                    folderSizeMode: .shallow,
                    trash: TrashAvailability(isEnabled: true, retentionDays: trashRetentionDays),
                    archiveExtensions: MockFileTree.archiveExtensions,
                    isVersionsEnabled: true
                )
            }
            client.fetchTrash = { _ in store.trashListing() }
            client.fetchTrashEntries = { _, itemID, path in
                guard let listing = store.trashEntries(itemID, path: path) else {
                    throw FilesClientError.server(statusCode: HTTPStatus.notFound.rawValue)
                }
                return listing
            }
            client.fetchTrashText = { _, itemID, path in
                guard let text = store.trashText(itemID, path: path) else {
                    throw FilesClientError.server(statusCode: HTTPStatus.notFound.rawValue)
                }
                return text
            }
            client.restoreTrash = { _, target, _, _, _ in
                switch target {
                case let .items(ids): store.restore(ids)
                case let .entries(itemID, paths): store.restoreEntries(itemID, paths: paths)
                }
            }
            client.purgeTrash = { _, ids, _ in store.purge(ids) }
            client.emptyTrash = { _ in store.emptyTrash() }
        }

        private static func installTreeTransferMocks(
            into client: inout FilesClient,
            store: MockFileTree,
            scenario: Scenario
        ) {
            client.transferItems = { _, items, destination, operation, onProgress in
                guard scenario == .slowOperations else {
                    return store.transfer(items, to: destination, operation: operation)
                }
                onProgress?(heldProgress)
                try await Task.sleep(for: .seconds(heldSeconds))
                return store.transfer(items, to: destination, operation: operation)
            }
            client.compressItems = { _, items in store.compress(items) }
            client.listArchive = { _, _, inside in
                ArchiveListing(
                    inside: inside,
                    entries: inside.isEmpty
                        ? UITestFixture.File.archiveEntries.map {
                            ArchiveListingEntry(path: $0.name, name: $0.name, isDirectory: false, size: 1024)
                        }
                        : []
                )
            }
            client.extractZipHere = { _, archive, _ in [store.extractHere(archive)] }
        }

        private static func installTreeInfoMocks(into client: inout FilesClient, store: MockFileTree) {
            let volumes = client.volumes
            client.fetchUsage = { serverURL, path in
                let isVolume = try await volumes(serverURL).contains { $0.path == path }
                let total: Int64 = isVolume ? UITestFixture.volumeBytes : 0
                let used: Int64 = isVolume ? total * 3 / 8 : 0
                return StorageUsage(
                    path: path,
                    size: isVolume ? used : store.metadata(at: path).directory?.totalSize ?? 0,
                    free: total - used,
                    total: total
                )
            }
            client.fetchMetadata = { _, path in store.metadata(at: path) }
            client.offlineDownloadFile = { _, item, onProgress in
                onProgress(1)
                return URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(item.name)
            }
            client.search = { _, scopePath, query, _ in
                let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { return [] }
                return store.search(
                    trimmed,
                    under: scopePath,
                    contentMatches: Set(UITestFixture.File.searchFixtures.map(\.name))
                )
            }
        }
    }
#endif
