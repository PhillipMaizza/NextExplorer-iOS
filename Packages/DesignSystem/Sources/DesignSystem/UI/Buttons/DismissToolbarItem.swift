import SwiftUI

public struct DismissToolbarItem: ToolbarContent {
    private let title: String
    private let action: () -> Void

    public init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    public var body: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            #if os(iOS)
                Button(action: action) {
                    IconKit.close.foregroundStyle(Color.primaryDS)
                }
                .accessibilityLabel(title)
            #else
                Button(title, action: action)
            #endif
        }
    }
}
