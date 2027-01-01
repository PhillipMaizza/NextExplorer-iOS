import CoreModels
import Testing
import TestUtils

struct ServerFolderTests {
    @Test(
        "The trail of a server folder starts at the root the server allows",
        arguments: [
            ("/srv", "/srv", ["/srv"]),
            ("/srv/media/films", "/srv", ["/srv", "/srv/media", "/srv/media/films"]),
            ("/srv/media", "/", ["/", "/srv", "/srv/media"]),
        ]
    )
    func trail(path: String, root: String, paths: [String]) {
        #expect(PathCrumb.serverTrail(for: path, below: root).map(\.path) == paths)
    }

    @Test("A server folder keeps its full path as its id", arguments: ["/srv", "/srv/media"])
    func item(path: String) {
        let item = FileItem(serverDirectory: AdminDirectory(
            name: String(path.split(separator: "/").last ?? ""),
            path: path
        ))

        #expect(item.id == path)
        #expect(item.isDirectory)
    }
}
