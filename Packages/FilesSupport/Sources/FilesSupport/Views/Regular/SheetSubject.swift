import CoreModels
import DesignSystem
import Localization
import SwiftUI

public struct SheetSubject: View {
    public init(name: String, isDirectory: Bool, location: String, label: Binding<String>) {
        self.name = name

        self.isDirectory = isDirectory

        self.location = location

        self.label = label
    }

    let name: String
    let isDirectory: Bool
    let location: String
    let label: Binding<String>

    public var body: some View {
        HStack(spacing: .space12) {
            ItemTile(name: name, isDirectory: isDirectory, size: .size40)
            VStack(alignment: .leading, spacing: .space4) {
                DSTextField(L10n.CreateShare.sectionLabel, text: label, prompt: name)
                    .environment(\.hasOuterFieldLabel, true)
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
    .background(Color.regularCard)
}
