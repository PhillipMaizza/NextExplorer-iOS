import CoreModels

extension FileClipboard {
    var cutItemPaths: Set<String> {
        operation == .move ? sourceItemPaths : []
    }
}
