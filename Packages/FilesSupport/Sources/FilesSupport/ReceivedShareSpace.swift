import CoreModels

public enum ReceivedShareSpace {
    public static let rootPath = PersonalSpace.receivedSharesRootPath

    public static func shareRoot(of path: String) -> String? {
        PersonalSpace.receivedShareRoot(of: path)
    }
}
