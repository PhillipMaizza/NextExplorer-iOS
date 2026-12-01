#if os(macOS)
    @testable import FilesFeature
    import Testing
    import TestUtils

    struct MacRawTextSupportTests {
        @Test(
            "text and source files, and files with no extension, can be viewed as text",
            arguments: [
                TestFile.notes, "README.md", "app.swift", "data.json", "page.html", "config.yaml",
                "Makefile", "Dockerfile", "README",
            ]
        )
        func textFiles(name: String) {
            #expect(MacRawTextSupport.applies(toFileNamed: name))
        }

        @Test(
            "binary files only offer Open With",
            arguments: [TestFile.photo, "movie.mp4", TestFile.report, TestFile.archive, "disk.dmg", "song.mp3"]
        )
        func binaryFiles(name: String) {
            #expect(!MacRawTextSupport.applies(toFileNamed: name))
        }
    }
#endif
