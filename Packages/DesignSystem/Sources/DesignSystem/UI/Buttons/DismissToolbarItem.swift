import SwiftUI

public struct DismissToolbarItem: ToolbarContent {
    private let title: String
    private let action: () -> Void
    @Environment(\.screen) private var screen

    public init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    private var isTrailing: Bool {
        screen == .phone
    }

    public var body: some ToolbarContent {
        #if os(iOS)
            if isTrailing, #available(iOS 26.0, *) {
                ToolbarSpacer(.fixed, placement: .topBarTrailing)
            }
            ToolbarItem(placement: isTrailing ? .topBarTrailing : .topBarLeading) {
                Button(action: action) {
                    IconKit.close.foregroundStyle(Color.primaryDS)
                }
                .accessibilityLabelWithTooltip(title)
            }
        #else
            ToolbarItem(placement: .cancellationAction) {
                Button(title, action: action)
            }
        #endif
    }
}
