import SwiftUI

/// The pinned action strip every presented card sheet shares: whatever buttons a sheet puts
/// in `DSDynamicHeightSheet`'s `footer:` closure, wrapped with the one standard padding.
///
/// On iOS the strip sits straight on the sheet's frosted surface (a second surface would read as a
/// darker band), and the system's scroll edge effect keeps it legible over scrolling content. On a
/// Mac an opaque `backgroundPrimary` fill does that; either way there is deliberately no `Divider()`.
public struct DSSheetFooter<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        content
            .padding(.horizontal, .space24)
            .padding(.top, .space8)
            .padding(.bottom, .space24)
            .frame(maxWidth: .infinity)
        #if os(macOS)
            .background(Color.backgroundPrimary)
        #endif
    }
}

#Preview("Single button") {
    DSSheetFooter {
        DSButton("Save", style: .primary) {}
    }
    .background(Color.backgroundSecondary)
}

#Preview("Cancel / Save") {
    DSSheetFooter {
        HStack(spacing: .space12) {
            DSButton("Cancel", style: .ghost) {}
            DSButton("Save", style: .primary) {}
        }
    }
    .background(Color.backgroundSecondary)
}
