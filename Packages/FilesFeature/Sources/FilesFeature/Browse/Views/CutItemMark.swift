import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

extension View {
    func cutTile(_ isCut: Bool) -> some View {
        overlay(alignment: .topTrailing) {
            if isCut {
                CutGlyph().padding(.space8)
            }
        }
        .opacity(isCut ? BrowseTableMetrics.cutRowOpacity : 1)
    }
}

#Preview("Cut row") {
    FileRowView(
        item: FileItem(name: "Beach.jpg", path: "", dateModified: .distantPast, size: 3_100_000, kind: "jpg"),
        isCut: true
    )
    .padding()
}
