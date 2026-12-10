#if DEBUG
    import CoreModels
    import FilesClient
    import Foundation

    extension MockFileTree {
        func trashListing() -> TrashListing {
            locked { TrashListing(
                isEnabled: true,
                retentionDays: UITestSupport.trashRetentionDays,
                items: trash.map(\.item)
            ) }
        }

        func trashEntries(_ itemID: TrashItem.ID, path: String) -> TrashFolderListing? {
            locked {
                guard let trashed = trash.first(where: { $0.item.id == itemID }) else { return nil }
                let key = path.isEmpty ? trashed.original.id : "\(trashed.original.id)/\(path)"
                let entries = (trashed.subtree[key] ?? []).map {
                    TrashEntry(name: $0.name, isDirectory: $0.isDirectory, size: $0.size, modifiedAt: $0.dateModified)
                }
                return TrashFolderListing(item: trashed.item, path: path, entries: entries)
            }
        }

        func trashText(_ itemID: TrashItem.ID, path: String) -> TrashText? {
            locked {
                guard let trashed = trash.first(where: { $0.item.id == itemID }),
                      let content = trashed.texts[path]
                else { return nil }
                let name = path.split(separator: "/").last.map(String.init) ?? trashed.item.name
                return TrashText(name: name, content: content)
            }
        }

        func restore(_ ids: [TrashItem.ID]) -> TrashActionResult {
            locked {
                TrashActionResult(items: ids.map { id in
                    guard let index = trash.firstIndex(where: { $0.item.id == id }) else {
                        return .init(key: id, status: .notFound)
                    }
                    let trashed = trash.remove(at: index)
                    let parent = trashed.original.path
                    let name = freeName(trashed.original.name, in: parent)
                    let restored = Self.relocated(trashed.original, to: parent, named: name)
                    folders[parent, default: []].append(restored)
                    for (key, items) in trashed.subtree {
                        let newKey = restored.id + key.dropFirst(trashed.original.id.count)
                        folders[newKey] = items.map { Self.relocated($0, to: newKey, named: $0.name) }
                    }
                    return .init(
                        key: id,
                        status: .restored,
                        name: trashed.original.name,
                        restoredName: name,
                        path: parent,
                        isRenamed: name != trashed.original.name
                    )
                })
            }
        }

        func restoreEntries(_ itemID: TrashItem.ID, paths: [String]) -> TrashActionResult {
            locked {
                guard let index = trash.firstIndex(where: { $0.item.id == itemID }) else {
                    return TrashActionResult(items: paths.map { .init(key: $0, status: .notFound) })
                }
                var trashed = trash[index]
                let entries = paths.map { path -> TrashActionResult.Entry in
                    let full = "\(trashed.original.id)/\(path)"
                    let parent = (full as NSString).deletingLastPathComponent
                    guard let child = trashed.subtree[parent]?.first(where: { $0.id == full }) else {
                        return .init(key: path, status: .notFound)
                    }
                    addMissingFolders(parent, dated: trashed.original.dateModified)
                    let name = freeName(child.name, in: parent)
                    let restored = Self.relocated(child, to: parent, named: name)
                    folders[parent, default: []].append(restored)
                    for (key, items) in trashed.subtree where key == full || key.hasPrefix("\(full)/") {
                        let newKey = restored.id + key.dropFirst(full.count)
                        folders[newKey] = items.map { Self.relocated($0, to: newKey, named: $0.name) }
                        trashed.subtree[key] = nil
                    }
                    trashed.subtree[parent]?.removeAll { $0.id == full }
                    return .init(
                        key: path,
                        status: .restored,
                        name: child.name,
                        restoredName: name,
                        path: parent,
                        isRenamed: name != child.name
                    )
                }
                trash[index] = trashed
                return TrashActionResult(items: entries)
            }
        }

        func addMissingFolders(_ path: String, dated date: Date) {
            var parent = ""
            for component in path.split(separator: "/").map(String.init) {
                let id = parent.isEmpty ? component : "\(parent)/\(component)"
                if !children(of: parent).contains(where: { $0.id == id }) {
                    folders[parent, default: []].append(FileItem(
                        name: component,
                        path: parent,
                        dateModified: date,
                        size: 0,
                        kind: FileItem.directoryKind
                    ))
                }
                if folders[id] == nil {
                    folders[id] = []
                }
                parent = id
            }
        }

        func purge(_ ids: [TrashItem.ID]) -> TrashActionResult {
            locked {
                TrashActionResult(items: ids.map { id in
                    let before = trash.count
                    trash.removeAll { $0.item.id == id }
                    return .init(key: id, status: trash.count < before ? .purged : .notFound)
                })
            }
        }

        func emptyTrash() -> TrashEmptySummary {
            locked {
                defer { trash = [] }
                return TrashEmptySummary(purged: trash.count)
            }
        }
    }
#endif
