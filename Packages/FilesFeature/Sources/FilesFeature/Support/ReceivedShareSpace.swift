import CoreModels

enum ReceivedShareSpace {
    static let rootPath = PersonalSpace.receivedSharesRootPath

    static func shareRoot(of path: String) -> String? {
        PersonalSpace.receivedShareRoot(of: path)
    }
}
