import DesignSystem
import SwiftUI

struct InspectorPane<Inspector: View>: ViewModifier {
    let isOpen: Bool
    var onOpen: (() -> Void)?
    let onClose: () -> Void
    @ViewBuilder let inspector: () -> Inspector

    @State private var isHeld = false

    private var motion: Animation {
        #if os(iOS)
            DSMotion.paneResize
        #else
            DSMotion.stateFade
        #endif
    }

    private var isReserved: Bool {
        #if os(iOS)
            isOpen
        #else
            isOpen || isHeld
        #endif
    }

    func body(content: Content) -> some View {
        HStack(spacing: 0) {
            content
                .frame(maxWidth: .infinity)
                .clipped()
            if isReserved {
                Color.clear
                    .frame(width: InspectorMetrics.reserve)
            }
        }
        #if os(iOS)
        .animation(motion, value: isReserved)
        #endif
        .overlay(alignment: .trailing) {
            ZStack {
                if isOpen {
                    inspector()
                        .inspectorColumn()
                        .transition(.move(edge: .trailing))
                }
            }
            .animation(motion, value: isOpen)
            #if os(iOS)
                .padding(.trailing, PaneInset.section)
            #endif
        }
        #if os(macOS)
        .task(id: isOpen) {
            guard !isOpen else {
                isHeld = true
                return
            }
            guard await (try? DSMotion.waitForStep(.seconds(DSMotion.stateFadeDuration))) != nil else { return }
            isHeld = false
        }
        .onExitCommand(perform: isOpen ? onClose : nil)
        #endif
        .focusedSceneValue(\.closeInspector, isOpen ? InspectorAction(perform: onClose) : nil)
        .focusedSceneValue(\.openInspector, isOpen ? nil : onOpen.map { InspectorAction(perform: $0) })
    }
}

public extension View {
    func inspectorPane(
        isOpen: Bool,
        onOpen: (() -> Void)? = nil,
        onClose: @escaping () -> Void,
        @ViewBuilder inspector: @escaping () -> some View
    ) -> some View {
        modifier(InspectorPane(isOpen: isOpen, onOpen: onOpen, onClose: onClose, inspector: inspector))
    }
}

#if os(macOS)
    private struct InspectorPanePreview: View {
        @State var isOpen: Bool

        var body: some View {
            Color.regularChrome
                .inspectorPane(isOpen: isOpen, onOpen: { isOpen = true }, onClose: { isOpen = false }) {
                    Color.regularCard
                }
                .padding(.space24)
                .frame(width: MacPeekMetrics.previewWidth, height: MacPeekMetrics.previewHeight)
        }
    }

    #Preview("Open") {
        InspectorPanePreview(isOpen: true)
    }

    #Preview("Closed") {
        InspectorPanePreview(isOpen: false)
    }
#endif
