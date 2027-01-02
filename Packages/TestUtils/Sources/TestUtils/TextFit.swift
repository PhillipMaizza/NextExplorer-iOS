import SwiftUI

@MainActor
public enum TextFit {
    public static func size(of view: some View, width: CGFloat? = nil) -> CGSize {
        let proposal = CGSize(width: width ?? .greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        #if os(macOS)
            return NSHostingController(rootView: view).sizeThatFits(in: proposal)
        #else
            return UIHostingController(rootView: view).sizeThatFits(in: proposal)
        #endif
    }
}
