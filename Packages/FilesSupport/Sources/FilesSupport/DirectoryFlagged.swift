import CoreModels
import DesignSystem
import SwiftUI

public protocol DirectoryFlagged {
    var isDirectory: Bool { get }
}

public extension DirectoryFlagged {
    var outlineIcon: Image {
        isDirectory ? IconKit.folder : IconKit.document
    }
}

extension SearchResultItem: DirectoryFlagged {}
extension Share: DirectoryFlagged {}
