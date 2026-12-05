import CoreModels
import Dependencies
import FilesClient
@testable import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

@MainActor
struct VersionsModelTests {
    private let serverURL = URL(string: TestHost.exampleURLString)!
    private static let account = "demo"

    /// One version whose id is the file's path, so a history says which file it belongs to.
    private nonisolated static func history(for path: String) -> FileVersionHistory {
        FileVersionHistory(
            isEnabled: true,
            versions: [FileVersion(id: path, size: 1, modifiedAt: MockDate.date, capturedAt: MockDate.date)],
            totalBytes: 1,
            rights: .init(canSee: true, canDownload: true, canRestore: true, canRemove: true)
        )
    }

    private static func file(_ name: String) -> FileItem {
        FileItem(name: name, path: TestFolder.docs, dateModified: MockDate.date, size: 1, kind: TestKind.text)
    }

    @Test
    func aRestoreThatFinishesAfterTheSelectionMovedKeepsTheNewFilesHistory() async throws {
        let (gate, release) = AsyncStream<Void>.makeStream()
        let model = withDependencies {
            $0.filesClient.fetchVersions = { _, path in Self.history(for: path) }
            $0.filesClient.restoreVersion = { _, _, _ in
                for await _ in gate {
                    return
                }
            }
        } operation: {
            VersionsModel()
        }
        let first = Self.file(TestFile.aText)
        let second = Self.file(TestFile.bText)

        await model.load(item: first, serverURL: serverURL, account: Self.account)
        let version = try #require(model.history?.versions.first)
        let restore = model.restoreConfirmed(version)
        await model.load(item: second, serverURL: serverURL, account: Self.account)
        release.yield()
        await restore?.value

        #expect(model.history?.versions.first?.id == second.id)
        #expect(model.errorMessage == nil)
    }

    @Test
    func aRestoreRefreshesTheHistoryAndTellsTheListing() async throws {
        let didChangeFiles = LockIsolated(false)
        let model = withDependencies {
            $0.filesClient.fetchVersions = { _, path in Self.history(for: path) }
            $0.filesClient.restoreVersion = { _, _, _ in }
        } operation: {
            VersionsModel()
        }
        model.onFilesChanged = { didChangeFiles.setValue(true) }
        let item = Self.file(TestFile.aText)

        await model.load(item: item, serverURL: serverURL, account: Self.account)
        let version = try #require(model.history?.versions.first)
        model.versionToRestore = version
        await model.restoreConfirmed(version)?.value

        #expect(model.versionToRestore == nil)
        #expect(model.history?.versions.first?.id == item.id)
        #expect(didChangeFiles.value)
        #expect(model.statusMessage == L10n.FileInfo.versionRestored(item.name))
    }

    @Test
    func viewingATextVersionOpensItsContentInASheet() async throws {
        let model = withDependencies {
            $0.filesClient.fetchVersions = { _, path in Self.history(for: path) }
            $0.filesClient.versionText = { _, _, _ in
                FileVersionText(name: TestFile.aText, size: 4, modifiedAt: MockDate.date, content: "body")
            }
        } operation: {
            VersionsModel()
        }
        await model.load(item: Self.file(TestFile.aText), serverURL: serverURL, account: Self.account)
        let version = try #require(model.history?.versions.first)

        #expect(model.canViewText)
        await model.viewText(version)?.value

        #expect(model.textPreview?.content == "body")
        #expect(model.textPreview?.id == version.id)
        #expect(model.errorMessage == nil)
    }

    @Test
    func aFailedTextReadShowsTheServerMessageAndNoSheet() async throws {
        let model = withDependencies {
            $0.filesClient.fetchVersions = { _, path in Self.history(for: path) }
            $0.filesClient.versionText = { _, _, _ in
                throw FilesClientError.serverMessage(statusCode: 400, message: "Too large to read as text.")
            }
        } operation: {
            VersionsModel()
        }
        await model.load(item: Self.file(TestFile.aText), serverURL: serverURL, account: Self.account)
        let version = try #require(model.history?.versions.first)

        await model.viewText(version)?.value

        #expect(model.textPreview == nil)
        #expect(model.errorMessage == "Too large to read as text.")
    }

    @Test
    func onlyTextFilesOfferTheirVersionsAsText() async {
        let model = withDependencies {
            $0.filesClient.fetchVersions = { _, path in Self.history(for: path) }
        } operation: {
            VersionsModel()
        }
        await model.load(item: Self.file(TestFile.photo), serverURL: serverURL, account: Self.account)
        #expect(!model.canViewText)
    }

    @Test
    func pickingAFileAsksBeforeReplacingAndThenWritesThroughTheClient() async throws {
        let replaced = LockIsolated<[String]>([])
        let didChangeFiles = LockIsolated(false)
        let model = withDependencies {
            $0.filesClient.fetchVersions = { _, path in Self.history(for: path) }
            $0.filesClient.replaceWithVersion = { _, path, versionID, target in
                replaced.withValue { $0.append("\(path)|\(versionID)|\(target)") }
            }
        } operation: {
            VersionsModel()
        }
        model.onFilesChanged = { didChangeFiles.setValue(true) }
        let item = Self.file(TestFile.aText)
        await model.load(item: item, serverURL: serverURL, account: Self.account)
        let version = try #require(model.history?.versions.first)

        model.beginReplace(version)
        #expect(model.replacePicker != nil)

        model.pickerFinished(.confirmed(destination: TestPath.docsNotes), version: version)
        #expect(model.replacePicker == nil)
        let replacement = try #require(model.replacement)
        #expect(replacement.targetPath == TestPath.docsNotes)
        #expect(replaced.value.isEmpty)

        await model.replaceConfirmed(replacement)?.value
        #expect(model.statusMessage == L10n.FileInfo.versionReplaced(TestFile.notes))
        #expect(replaced.value == ["\(item.id)|\(version.id)|\(TestPath.docsNotes)"])
        #expect(model.replacement == nil)
        #expect(didChangeFiles.value)
    }

    @Test
    func cancellingTheFileChooserWritesNothing() async throws {
        let model = withDependencies {
            $0.filesClient.fetchVersions = { _, path in Self.history(for: path) }
        } operation: {
            VersionsModel()
        }
        await model.load(item: Self.file(TestFile.aText), serverURL: serverURL, account: Self.account)
        let version = try #require(model.history?.versions.first)

        model.beginReplace(version)
        model.pickerFinished(.cancelled, version: version)

        #expect(model.replacePicker == nil)
        #expect(model.replacement == nil)
    }

    @Test
    func aFailedReplaceShowsTheServerMessage() async throws {
        let model = withDependencies {
            $0.filesClient.fetchVersions = { _, path in Self.history(for: path) }
            $0.filesClient.replaceWithVersion = { _, _, _, _ in
                throw FilesClientError.serverMessage(
                    statusCode: 400,
                    message: "The file to replace must be an existing file."
                )
            }
        } operation: {
            VersionsModel()
        }
        await model.load(item: Self.file(TestFile.aText), serverURL: serverURL, account: Self.account)
        let version = try #require(model.history?.versions.first)

        await model.replaceConfirmed(VersionReplacement(
            version: version,
            targetPath: TestPath.docsNotes
        ))?.value

        #expect(model.errorMessage == "The file to replace must be an existing file.")
    }

    @Test
    func aLongTextVersionIsCutShortAndSaysSo() async throws {
        let long = String(repeating: "a", count: 200_001)
        let model = withDependencies {
            $0.filesClient.fetchVersions = { _, path in Self.history(for: path) }
            $0.filesClient.versionText = { _, _, _ in
                FileVersionText(name: TestFile.aText, size: 200_001, modifiedAt: MockDate.date, content: long)
            }
        } operation: {
            VersionsModel()
        }
        await model.load(item: Self.file(TestFile.aText), serverURL: serverURL, account: Self.account)
        let version = try #require(model.history?.versions.first)

        await model.viewText(version)?.value

        #expect(model.textPreview?.isTruncated == true)
        #expect(model.textPreview?.content.count == 200_000)
    }

    @Test
    func theNextChangeClearsTheStatusMessage() async throws {
        let model = withDependencies {
            $0.filesClient.fetchVersions = { _, path in Self.history(for: path) }
            $0.filesClient.replaceWithVersion = { _, _, _, _ in }
            $0.filesClient.versionText = { _, _, _ in
                FileVersionText(name: TestFile.aText, size: 1, modifiedAt: MockDate.date, content: "x")
            }
            $0.filesClient.updateVersion = { _, _, _, _, _ in
                FileVersion(id: "v", size: 1, modifiedAt: MockDate.date, capturedAt: MockDate.date)
            }
        } operation: {
            VersionsModel()
        }
        await model.load(item: Self.file(TestFile.aText), serverURL: serverURL, account: Self.account)
        let version = try #require(model.history?.versions.first)
        await model.replaceConfirmed(VersionReplacement(
            version: version,
            targetPath: TestPath.docsNotes
        ))?.value
        #expect(model.statusMessage != nil)

        let pinning = model.togglePin(version)
        #expect(model.statusMessage == nil)
        await pinning?.value

        await model.replaceConfirmed(VersionReplacement(
            version: version,
            targetPath: TestPath.docsNotes
        ))?.value
        #expect(model.statusMessage != nil)
        model.viewText(version)
        #expect(model.statusMessage == nil)
    }

    #if os(iOS)
        @Test
        func aDownloadedVersionGoesToTheShareSheetAndIsDroppedAfter() async throws {
            let written = LockIsolated<URL?>(nil)
            let model = withDependencies {
                $0.filesClient.fetchVersions = { _, path in Self.history(for: path) }
                $0.filesClient.downloadVersion = { _, _, _, destination in
                    try Data().write(to: destination)
                    written.setValue(destination)
                }
            } operation: {
                VersionsModel()
            }
            await model.load(item: Self.file(TestFile.aText), serverURL: serverURL, account: Self.account)
            let version = try #require(model.history?.versions.first)

            await model.download(version)?.value

            let url = try #require(written.value)
            #expect(model.sharedDownload?.urls == [url])
            #expect(url.lastPathComponent.hasPrefix((TestFile.aText as NSString).deletingPathExtension))
            model.shareFinished()
            #expect(model.sharedDownload == nil)
            #expect(!FileManager.default.fileExists(atPath: url.path))
        }

        @Test
        func aDownloadedVersionOfAFileNamedWithParentFoldersStaysInItsOwnFolder() async throws {
            let destination = LockIsolated<URL?>(nil)
            let model = withDependencies {
                $0.filesClient.fetchVersions = { _, path in Self.history(for: path) }
                $0.filesClient.downloadVersion = { _, _, _, url in destination.setValue(url) }
            } operation: {
                VersionsModel()
            }
            await model.load(item: Self.file(Constants.climbingName), serverURL: serverURL, account: Self.account)
            let version = try #require(model.history?.versions.first)

            await model.download(version)?.value

            let url = try #require(destination.value)
            #expect(url.deletingLastPathComponent().deletingLastPathComponent().standardizedFileURL.path
                == FileManager.default.temporaryDirectory.standardizedFileURL.path)
            #expect(url.lastPathComponent.hasPrefix(Constants.climbedBase))
            model.shareFinished()
        }
    #endif

    private enum Constants {
        static let climbingName = "../../Documents/notes.txt"
        static let climbedBase = "notes ("
    }

    struct DialogCase: Sendable, CustomTestStringConvertible {
        let name: String
        let dialog: VersionsDialog

        var testDescription: String {
            name
        }
    }

    private nonisolated static let sampleVersion = FileVersion(
        id: "v",
        size: 1,
        modifiedAt: MockDate.date,
        capturedAt: MockDate.date
    )

    @Test(
        "A preset dialog stays open while other dialogs' fields are cleared, and its own field closes it",
        arguments: [
            DialogCase(name: "restore", dialog: .restore(sampleVersion, target: nil)),
            DialogCase(name: "rename", dialog: .rename(sampleVersion, draft: "draft")),
            DialogCase(name: "delete", dialog: .delete(sampleVersion)),
            DialogCase(name: "delete all", dialog: .deleteAll),
        ]
    )
    func presettingADialogOpensOnlyThatDialog(_ testCase: DialogCase) {
        let model = VersionsModel()

        model.dialog = testCase.dialog
        model.textPreview = nil
        model.replacement = nil
        model.replacePicker = nil

        #expect(model.dialog == testCase.dialog)
        model.versionToRestore = nil
        model.versionToRename = nil
        model.versionToDelete = nil
        model.isConfirmingDeleteAll = false
        #expect(model.dialog == nil)
    }

    @Test
    func renamingKeepsItsDraftInTheDialog() {
        let model = VersionsModel()

        model.beginRename(Self.sampleVersion)
        model.renameDraft = "Final"

        #expect(model.dialog == .rename(Self.sampleVersion, draft: "Final"))
    }
}
