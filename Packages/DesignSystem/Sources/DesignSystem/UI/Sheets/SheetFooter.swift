import SwiftUI

/// The pinned action strip every presented card sheet shares: whatever buttons a sheet puts
/// in `DSDynamicHeightSheet`'s `footer:` closure, wrapped with the one standard padding.
///
/// On iOS the strip sits straight on the sheet's frosted surface (a second surface would read as a
/// darker band); the sheet ends its scrolling content above the strip. On a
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
        Button("Save") {}
            .buttonStyle(.ds(.primary, width: .full))
    }
    .background(Color.backgroundSecondary)
}

#Preview("Cancel / Save") {
    DSSheetFooter {
        DSButtonPair {
            Button("Save") {}
                .buttonStyle(.ds(.primary, width: .full))
        } other: {
            Button("Cancel") {}
                .buttonStyle(.ds(.ghost, width: .full))
        }
    }
    .background(Color.backgroundSecondary)
}
