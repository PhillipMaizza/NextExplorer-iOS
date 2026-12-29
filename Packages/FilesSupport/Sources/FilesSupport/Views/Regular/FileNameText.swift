import AppStorageKeys
import CoreModels
import DesignSystem
import SwiftUI

public struct FileNameText: View {
    public init(name: String, isDirectory: Bool) {
        self.name = name

        self.isDirectory = isDirectory
    }

    let name: String
    let isDirectory: Bool
    @AppStorage(AppStorageKeys.showFilenameExtensions) private var shouldShowFilenameExtensions = true
    @Environment(\.backgroundProminence) private var prominence

    public var body: some View {
        Text(displayFileName(name, isDirectory: isDirectory, showExtension: shouldShowFilenameExtensions))
            .fontWeight(prominence == .increased ? .semibold : .regular)
            .lineLimit(BrowseTableMetrics.nameLineLimit)
            .truncationMode(.middle)
    }
}

#Preview {
    VStack(alignment: .leading, spacing: .space8) {
        FileNameText(name: SampleName.reportPDF, isDirectory: false)
        FileNameText(name: "Projects.v2", isDirectory: true)
        FileNameText(name: ".env", isDirectory: false)
    }
    .padding(.space16)
}
