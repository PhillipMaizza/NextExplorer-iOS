#if os(macOS)
    import AppKit

    struct MacResponderChain {
        var isSheetInFront: @MainActor () -> Bool
        var send: @MainActor (Selector) -> Void

        static let live = MacResponderChain(
            isSheetInFront: { NSApp.keyWindow?.isSheet == true },
            send: { NSApp.sendAction($0, to: nil, from: nil) }
        )
    }
#endif
