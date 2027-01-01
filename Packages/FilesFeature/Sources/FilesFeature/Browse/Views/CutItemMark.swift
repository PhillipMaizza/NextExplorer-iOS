import DesignSystem
import FilesSupport
import Localization
import SwiftUI

extension View {
    func cutRow(_ isCut: Bool) -> some View {
        HStack(spacing: .space8) {
            self
            if isCut {
                CutGlyph()
            }
        }
        .opacity(isCut ? BrowseTableMetrics.cutRowOpacity : 1)
    }

    func cutTile(_ isCut: Bool) -> some View {
        overlay(alignment: .topTrailing) {
            if isCut {
                CutGlyph().padding(.space8)
            }
        }
        .opacity(isCut ? BrowseTableMetrics.cutRowOpacity : 1)
    }
}

private struct CutGlyph: View {
    var body: some View {
        IconKit.cut
            .iconFrame(.iconSmall)
            .foregroundStyle(Color.secondaryDS)
            .accessibilityLabel(L10n.Browse.actionCut)
    }
}

#Preview("Cut row") {
    FileRowView(name: "Beach.jpg", isDirectory: false, subtitle: "3,1 MB").cutRow(true).padding()
}
