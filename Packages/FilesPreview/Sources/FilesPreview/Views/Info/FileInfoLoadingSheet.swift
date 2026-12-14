import CoreModels
import DesignSystem
import SwiftUI

private enum Constants {
    static let progressVerticalPadding: CGFloat = .space24
}

/// Shown the instant "Get Info" is tapped, while `GET /api/metadata/*` is still in flight:
/// a separate, deliberately tiny sheet rather than a loading branch inside `FileInfoSheet`
/// itself: iOS doesn't reliably honor a `presentationDetents` change on an already presented
/// sheet (see `DSDynamicHeightSheet`), so growing one sheet from "spinner" to "full metadata"
/// gets stuck at the wrong height. Swapping to a *different* sheet identity once the fetch
/// resolves (`BrowseContentView.infoPhaseBinding`) gets a fresh presentation: and a fresh,
/// correctly measured height: instead.
public struct FileInfoLoadingSheet: View {
    let item: FileItem
    let onDismiss: () -> Void

    public init(
        item: FileItem,
        onDismiss: @escaping () -> Void
    ) {
        self.item = item
        self.onDismiss = onDismiss
    }

    public var body: some View {
        FileInfoSheet(item: item, metadata: nil, errorMessage: nil, onDismiss: onDismiss) {
            DSSpinner()
                .frame(maxWidth: .infinity)
                .padding(.vertical, Constants.progressVerticalPadding)
        }
    }
}

#Preview {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            FileInfoLoadingSheet(
                item: FileItem(
                    name: SampleName.photos,
                    path: "",
                    dateModified: Date(),
                    size: 0,
                    kind: FileItem.directoryKind
                ),
                onDismiss: {}
            )
        }
}
