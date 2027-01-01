@testable import CoreModels
import Foundation
import Testing
import TestUtils

@Suite("EditableTextFiles")
struct EditableTextFilesTests {
    @Test("Text and code files are editable, whatever the case", arguments: [
        SampleName.notesText,
        SampleName.readme,
        "app.js",
        "config.YAML",
        "script.sh",
        TestFile.dotFile,
        "styles.scss",
        "résumé 日本.TXT",
    ])
    func editable(name: String) {
        #expect(EditableTextFiles.isEditable(name: name))
    }

    @Test("Images, office files, archives and names without an extension are not", arguments: [
        TestFile.photo,
        TestFile.reportWord,
        "backup.zip",
        TestFile.makefile,
        "notes.",
        TestFile.clip,
        "PHOTO.JPG",
        TestPath.root,
    ])
    func notEditable(name: String) {
        #expect(!EditableTextFiles.isEditable(name: name))
    }

    @Test("The server can add file types of its own")
    func serverExtensions() {
        #expect(!EditableTextFiles.isEditable(name: "query.sql"))
        #expect(EditableTextFiles.isEditable(name: "query.sql", serverExtensions: ["sql"]))
    }

    @Test("ServerFeatures reads the editor's extra file types, lowercased")
    func decodesEditorExtensions() throws {
        let features = try CoreModelsFixture.serverFeaturesEditorExtensions.decode(ServerFeatures.self)
        #expect(features.editorExtensions == ["sql", "toml"])
        let none = try CoreModelsFixture.emptyObject.decode(ServerFeatures.self)
        #expect(none.editorExtensions.isEmpty)
    }
}
