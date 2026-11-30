import DesignSystem
import SwiftUI

struct MacInspectorPane<Inspector: View>: ViewModifier {
    let isOpen: Bool
    var onOpen: (() -> Void)?
    let onClose: () -> Void
    @ViewBuilder let inspector: () -> Inspector

    @State private var isHeld = false

    func body(content: Content) -> some View {
        HStack(spacing: 0) {
            content
                .frame(maxWidth: .infinity)
                .clipped()
            if isOpen || isHeld {
                Color.clear
                    .frame(width: MacInspectorMetrics.reserve)
            }
        }
        .overlay(alignment: .trailing) {
            ZStack {
                if isOpen {
                    inspector()
                        .macInspectorColumn()
                        .transition(.move(edge: .trailing))
                }
            }
            .animation(DSMotion.stateFade, value: isOpen)
            #if os(iOS)
                .padding(.trailing, PaneInset.section)
            #endif
        }
        .task(id: isOpen) {
            guard !isOpen else {
                isHeld = true
                return
            }
            guard await (try? DSMotion.waitForStep(.seconds(DSMotion.stateFadeDuration))) != nil else { return }
            isHeld = false
        }
        #if os(macOS)
        .onExitCommand(perform: isOpen ? onClose : nil)
        #endif
        .focusedSceneValue(\.closeMacInspector, isOpen ? MacInspectorAction(perform: onClose) : nil)
        .focusedSceneValue(\.openMacInspector, isOpen ? nil : onOpen.map { MacInspectorAction(perform: $0) })
    }
}

extension View {
    func macInspectorPane(
        isOpen: Bool,
        onOpen: (() -> Void)? = nil,
        onClose: @escaping () -> Void,
        @ViewBuilder inspector: @escaping () -> some View
    ) -> some View {
        modifier(MacInspectorPane(isOpen: isOpen, onOpen: onOpen, onClose: onClose, inspector: inspector))
    }
}

#if os(macOS)
    private struct MacInspectorPanePreview: View {
        @State var isOpen: Bool

        var body: some View {
            Color.macChrome
                .macInspectorPane(isOpen: isOpen, onOpen: { isOpen = true }, onClose: { isOpen = false }) {
                    Color.macCard
                }
                .padding(.space24)
                .frame(width: MacPeekMetrics.previewWidth, height: MacPeekMetrics.previewHeight)
        }
    }

    #Preview("Open") {
        MacInspectorPanePreview(isOpen: true)
    }

    #Preview("Closed") {
        MacInspectorPanePreview(isOpen: false)
    }
#endif
