import CoreModels
import Dependencies
import FilesClient
@testable import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

extension VersionsModelTests {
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
