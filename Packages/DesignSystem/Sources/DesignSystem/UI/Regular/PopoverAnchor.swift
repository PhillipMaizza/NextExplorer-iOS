#if os(iOS)
    import SwiftUI
    import UIKit

    public extension View {
        func dsPopoverAnchor(_ id: String) -> some View {
            background(PopoverAnchor(id: id))
        }
    }

    struct PopoverAnchor: UIViewRepresentable {
        let id: String

        func makeUIView(context _: Context) -> UIView {
            let view = UIView()
            view.isUserInteractionEnabled = false
            return view
        }

        func updateUIView(_ view: UIView, context _: Context) {
            view.restorationIdentifier = id
        }

        static func frame(of id: String, in window: UIWindow) -> CGRect? {
            window.layoutIfNeeded()
            return views(id, in: window)
                .map { $0.convert($0.bounds, to: window) }
                .first { !$0.isEmpty && window.bounds.contains($0) }
        }

        private static func views(_ id: String, in view: UIView) -> [UIView] {
            guard !view.isHidden else { return [] }
            return (view.restorationIdentifier == id ? [view] : []) + view.subviews.flatMap { views(id, in: $0) }
        }
    }

    #Preview {
        Text(verbatim: "Anchor").dsPopoverAnchor("preview")
    }
#endif
