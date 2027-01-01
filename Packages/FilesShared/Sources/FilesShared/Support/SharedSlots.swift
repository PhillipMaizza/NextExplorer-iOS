import CoreModels
import SwiftUI

public typealias SharedFilePreview = @MainActor (FileItem, URL) -> AnyView?

public struct SharedPeekRequest {
    public let item: FileItem?
    public let items: [FileItem]
    public let isPeeking: Binding<Bool>
    public let serverURL: URL
    public let isListFocused: FocusState<Bool>.Binding
    public let onSelect: (FileItem) -> Void
}
