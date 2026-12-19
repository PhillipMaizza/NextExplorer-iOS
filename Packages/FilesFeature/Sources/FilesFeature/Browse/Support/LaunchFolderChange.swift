import Foundation

struct LaunchFolderChange: Equatable {
    let old: String
    let new: String
}

enum LaunchFolderPrompt: Equatable {
    case change(LaunchFolderChange)
    case info
}
