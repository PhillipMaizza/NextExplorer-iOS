import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct SheetSubject: View {
    let name: String
    let isDirectory: Bool
    let location: String
    let label: Binding<String>

    var body: some View {
        HStack(spacing: .space12) {
            ItemTile(
                kind: (name as NSString).pathExtension.lowercased(),
                isDirectory: isDirectory,
                size: .size40
            )
            VStack(alignment: .leading, spacing: .space4) {
                RegularTextField(L10n.CreateShare.sectionLabel, text: label, prompt: name)
                if !location.isEmpty {
                    Text(PersonalSpace.trail(location))
                        .type(.caption(.regular), style: .secondary)
                        .lineLimit(1)
                        .truncationMode(.head)
                }
            }
        }
    }
}

#Preview("Subjects") {
    VStack(alignment: .leading, spacing: .space16) {
        SheetSubject(name: "Website", isDirectory: true, location: "Files/Developer", label: .constant(""))
        SheetSubject(
            name: SampleName.readme,
            isDirectory: false,
            location: "Files/Developer/bcn-holidays-ics",
            label: .constant("Docs")
        )
        SheetSubject(name: "Files", isDirectory: true, location: "", label: .constant(""))
    }
    .padding(.space24)
    .previewCanvasWidth(.sheet)
    .background(Color.macCard)
}
