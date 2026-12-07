#if DEBUG
    import CoreModels
    import FilesClient
    import Foundation

    /// The UI tests' server side file tree, in memory for one app launch: every operation acts on
    /// the folder it names, as the real server does, so a move leaves one folder and lands in another
    /// and undoing it brings it back. It starts from a seeded tree; folders made during the test
    /// start empty.
    /// The lock keeps it safe across the client's `@Sendable` async closures.
    final class MockFileTree: @unchecked Sendable {
        static let archiveExtensions = [Constants.archiveExtension]

        enum Constants {
            static let untitledFolder = "Untitled Folder"
            static let archiveKind = "zip"
            static let archiveExtension = "zip"
            static let multiItemArchiveName = "Archive"
            static let trashIDPrefix = "trash-"
            static let day: TimeInterval = 86400
        }

        /// A deleted item and the folders below it, kept to put back as they were. `texts` holds
        /// what its text files read, by their path inside it ("" is the item itself).
        struct Trashed {
            let item: TrashItem
            let original: FileItem
            var subtree: [String: [FileItem]]
            var texts: [String: String] = [:]
        }

        let lock = NSLock()
        /// Each folder's children, by folder path ("" is the root).
        var folders: [String: [FileItem]]
        /// The trash, newest first, as the server's trash keeps it.
        var trash: [Trashed] = []
        var nextTrashID = 0

        init(seed: [String: [FileItem]], trash: [Trashed] = []) {
            folders = seed
            self.trash = trash
        }

        func locked<T>(_ body: () -> T) -> T {
            lock.lock()
            defer { lock.unlock() }
            return body()
        }

        func list(_ path: String) -> [FileItem] {
            locked { children(of: path) }
        }

        func createFolder(in path: String, named name: String) -> FileItem {
            locked {
                let folder = FileItem(
                    name: freeName(name.isEmpty ? Constants.untitledFolder : name, in: path),
                    path: path,
                    dateModified: Date(),
                    size: 0,
                    kind: FileItem.directoryKind
                )
                folders[path, default: []].append(folder)
                folders[folder.id] = []
                return folder
            }
        }

        @discardableResult
        func addFile(named name: String, size: Int64, in path: String) -> FileItem {
            locked {
                let suffix = (name as NSString).pathExtension.lowercased()
                let file = FileItem(
                    name: freeName(name, in: path),
                    path: path,
                    dateModified: Date(),
                    size: size,
                    kind: suffix.isEmpty ? FileItem.unknownKind : suffix
                )
                folders[path, default: []].append(file)
                return file
            }
        }

        func rename(_ item: FileItem, to newName: String) -> FileItem {
            locked {
                let renamed = Self.relocated(item, to: item.path, named: newName)
                replaceChild(item.id, in: item.path, with: renamed)
                rekeySubtree(from: item.id, to: renamed.id)
                return renamed
            }
        }

        /// Into the trash unless `permanent`, as a server with its trash on does.
        func delete(_ items: [FileItem], permanent: Bool) -> DeleteOutcome {
            locked {
                let entries = items.map { item in
                    let subtree = subtree(of: item.id)
                    removeChild(item.id, from: item.path)
                    dropSubtree(item.id)
                    guard !permanent else { return DeleteOutcome.Entry(path: item.id, status: .deleted) }
                    nextTrashID += 1
                    let deletedAt = Date()
                    let trashed = TrashItem(
                        id: Constants.trashIDPrefix + String(nextTrashID),
                        name: item.name,
                        isDirectory: item.isDirectory,
                        size: item.size,
                        deletedAt: deletedAt,
                        expiresAt: deletedAt
                            .addingTimeInterval(Double(UITestSupport.trashRetentionDays) * Constants.day),
                        location: .mockVolume(item.path),
                        openPath: item.path
                    )
                    trash.insert(Trashed(item: trashed, original: item, subtree: subtree), at: 0)
                    return DeleteOutcome.Entry(path: item.id, status: .trashed)
                }
                return DeleteOutcome(items: entries)
            }
        }

        /// A move or a copy into `destination`. A name already taken there gets a free one, as the
        /// server keeps both.
        func transfer(_ items: [FileItem], to destination: String, operation: TransferOperation) -> TransferResult {
            locked {
                let entries = items.map { item in
                    let landed = Self.relocated(item, to: destination, named: freeName(item.name, in: destination))
                    folders[destination, default: []].append(landed)
                    if operation == .move {
                        removeChild(item.id, from: item.path)
                        rekeySubtree(from: item.id, to: landed.id)
                    } else {
                        copySubtree(from: item.id, to: landed.id)
                    }
                    return TransferResult.Entry(from: item.id, to: landed.id)
                }
                return TransferResult(destination: destination, items: entries)
            }
        }

        /// Everything below `scope`, as the server's search walks it: names holding the query first,
        /// then the files named in `contentMatches`, as if their contents held it.
        func search(_ query: String, under scope: String, contentMatches: Set<String>) -> SearchPage {
            locked {
                let found = items(under: scope)
                let named = found.filter { $0.name.localizedCaseInsensitiveContains(query) }
                let held = found.filter { !$0.isDirectory && contentMatches.contains($0.name) }
                let ordered = named + held.filter { !named.contains($0) }
                return SearchPage(items: ordered.map { item in
                    let isContentMatch = held.contains(item)
                    return SearchResultItem(
                        name: item.name,
                        path: item.path,
                        kind: SearchResultItem.kind(isDirectory: item.isDirectory),
                        matchLine: isContentMatch ? query : nil,
                        matchLineNumber: isContentMatch ? 1 : nil,
                        isNameMatch: named.contains(item),
                        isContentMatch: isContentMatch
                    )
                })
            }
        }

        /// A file's own facts, or a folder's totals over everything below it, as the info sheet and
        /// the offline estimate read them.
        func metadata(at path: String) -> FileMetadata {
            locked {
                let name = (path as NSString).lastPathComponent
                let item = folders[(path as NSString).deletingLastPathComponent]?.first { $0.name == name }
                let date = item?.dateModified ?? Date()
                if let item, !item.isDirectory {
                    return FileMetadata(
                        path: path,
                        name: name,
                        kind: item.kind,
                        size: item.size,
                        dateModified: date,
                        dateCreated: date
                    )
                }
                let below = items(under: path)
                let files = below.filter { !$0.isDirectory }
                return FileMetadata(
                    path: path,
                    name: name,
                    kind: FileItem.directoryKind,
                    size: 0,
                    dateModified: date,
                    dateCreated: date,
                    directory: FileMetadata.DirectorySummary(
                        totalSize: files.reduce(0) { $0 + $1.size },
                        fileCount: files.count,
                        dirCount: below.count - files.count,
                        isTruncated: false
                    )
                )
            }
        }

        func extractHere(_ archive: FileItem) -> FileItem {
            createFolder(in: archive.path, named: (archive.name as NSString).deletingPathExtension)
        }

        func compress(_ items: [FileItem]) -> FileItem {
            locked {
                let folder = items.first?.path ?? ""
                let base = items.count == 1 ? items[0].name : Constants.multiItemArchiveName
                let archive = FileItem(
                    name: freeName("\(base).\(Constants.archiveExtension)", in: folder),
                    path: folder,
                    dateModified: Date(),
                    size: 0,
                    kind: Constants.archiveKind
                )
                folders[folder, default: []].append(archive)
                return archive
            }
        }

        // MARK: Called with the lock held

        /// Everything listed below `scope`, in a stable order.
        func items(under scope: String) -> [FileItem] {
            folders
                .filter { path, _ in scope.isEmpty || path == scope || path.hasPrefix("\(scope)/") }
                .sorted { $0.key < $1.key }
                .flatMap(\.value)
        }

        func children(of path: String) -> [FileItem] {
            folders[path] ?? []
        }

        func replaceChild(_ id: String, in path: String, with item: FileItem) {
            var listed = children(of: path)
            if let index = listed.firstIndex(where: { $0.id == id }) {
                listed[index] = item
            }
            folders[path] = listed
        }

        func removeChild(_ id: String, from path: String) {
            folders[path] = children(of: path).filter { $0.id != id }
        }

        /// The folder at `old` and everything listed below it now live at `new`.
        func rekeySubtree(from old: String, to new: String) {
            for (key, items) in subtree(of: old) {
                folders[key] = nil
                let newKey = new + key.dropFirst(old.count)
                folders[newKey] = items.map { Self.relocated($0, to: newKey, named: $0.name) }
            }
        }

        func copySubtree(from old: String, to new: String) {
            for (key, items) in subtree(of: old) {
                let newKey = new + key.dropFirst(old.count)
                folders[newKey] = items.map { Self.relocated($0, to: newKey, named: $0.name) }
            }
        }

        func dropSubtree(_ path: String) {
            for key in subtree(of: path).keys {
                folders[key] = nil
            }
        }

        func subtree(of path: String) -> [String: [FileItem]] {
            folders.filter { $0.key == path || $0.key.hasPrefix(path + "/") }
        }

        /// `name`, or "name (2).ext", "name (3).ext"... when the folder already lists it.
        func freeName(_ name: String, in path: String) -> String {
            let taken = Set(children(of: path).map(\.name))
            guard taken.contains(name) else { return name }
            let base = (name as NSString).deletingPathExtension
            let ext = (name as NSString).pathExtension
            var copy = 2
            while true {
                let candidate = ext.isEmpty ? "\(base) (\(copy))" : "\(base) (\(copy)).\(ext)"
                if !taken.contains(candidate) {
                    return candidate
                }
                copy += 1
            }
        }

        static func relocated(_ item: FileItem, to path: String, named name: String) -> FileItem {
            item.changing(name: name, path: path)
        }
    }

    extension TrashItem.Location {
        static func mockVolume(_ path: String) -> Self {
            let parts = path.split(separator: "/", maxSplits: 1).map(String.init)
            return Self(isPersonal: false, name: parts.first, parent: parts.dropFirst().first ?? "")
        }
    }
#endif
