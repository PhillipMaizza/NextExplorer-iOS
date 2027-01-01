import DesignSystem
import Localization
import SwiftUI

private enum Metrics {
    static let width: CGFloat = 560
    static let height: CGFloat = 420
    static let padding: CGFloat = .space16
}

/// One version of a text file, read only: what it said, to look at before restoring it.
struct VersionTextSheet: View {
    let preview: VersionTextPreview
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            Text(preview.title)
                .type(.subtitle1, style: .primaryOnSurface)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Metrics.padding)
            Divider()
            ScrollView {
                Text(preview.content)
                    .font(.body.monospaced())
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Metrics.padding)
            }
            if preview.isTruncated {
                Divider()
                Text(L10n.FileInfo.versionTextTruncated)
                    .type(.body2(.regular), style: .secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Metrics.padding)
            }
            Divider()
            DialogButtons(
                confirmTitle: L10n.Common.close,
                cancelTitle: nil,
                onCancel: {},
                onConfirm: { dismiss() }
            )
            .padding(Metrics.padding)
        }
        .frame(width: Metrics.width, height: Metrics.height)
        .regularSheetSurface()
        .presentationSizing(.fitted)
    }
}

#Preview("Text version") {
    VersionTextSheet(
        preview: VersionTextPreview(
            id: "v1",
            title: "Nov 17, 2026 at 10:30",
            content: "Line one\nLine two\nLine three",
            isTruncated: false
        )
    )
}

#Preview("Empty text version") {
    VersionTextSheet(preview: VersionTextPreview(id: "v2", title: "Kept", content: "", isTruncated: false))
}

#Preview("Truncated text version") {
    VersionTextSheet(
        preview: VersionTextPreview(id: "v3", title: "Big log", content: "start of a long file", isTruncated: true)
    )
}
