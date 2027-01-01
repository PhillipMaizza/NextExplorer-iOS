import DesignSystem
import FilesSupport
import Localization
import SwiftUI

struct ExcludedPathsEditor: View {
    let environmentTitle: String
    let additionalTitle: String
    let emptyTitle: String
    let placeholder: String
    let addTitle: String
    let environmentPaths: [String]
    let displayedPaths: [String]
    let checkedPaths: [String]
    @Binding var newPath: String
    let isEnabled: Bool
    let onAdd: () -> Void
    let onToggle: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: ServerSettingsMetrics.contentSpacing) {
            if !environmentPaths.isEmpty {
                Card(environmentTitle) {
                    ForEach(environmentPaths, id: \.self) { path in
                        pathLabel(path)
                    }
                }
            }

            Card(additionalTitle) {
                if checkedPaths.isEmpty {
                    Text(emptyTitle)
                        .type(.body3(.regular), style: .tertiary)
                }
                FlushRows(edges: .top) {
                    ForEach(displayedPaths.filter(checkedPaths.contains), id: \.self) { path in
                        addedPath(path)
                            .padding(.vertical, ServerSettingsMetrics.choiceRowVerticalPadding)
                        Divider()
                    }
                }
                VStack(spacing: ServerSettingsMetrics.rowSpacing) {
                    DSTextField(L10n.ExcludedPaths.newPath, text: $newPath, prompt: Text(placeholder))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .onSubmit(onAdd)
                    Button(addTitle, action: onAdd)
                        .buttonStyle(.ds(.secondary, width: .full))
                        .disabled(newPath.trimmed.isEmpty)
                        .formActionAlignment()
                }
            }
        }
        .settingsDimmed(!isEnabled)
        .disabled(!isEnabled)
    }

    private func addedPath(_ path: String) -> some View {
        HStack(spacing: ServerSettingsMetrics.rowSpacing) {
            pathLabel(path)
            Spacer(minLength: ServerSettingsMetrics.rowSpacing)
            Button { onToggle(path) } label: {
                IconKit.removeCircle
                    .iconFrame(.size20)
                    .foregroundStyle(Color.negative)
                    .dsMinimumHitTarget()
            }
            .buttonStyle(DSPressableButtonStyle())
            .accessibilityLabel(L10n.UserDetail.volumeRemoveAccessibility(path))
        }
    }

    private func pathLabel(_ path: String) -> some View {
        Text(path)
            .type(.body3(.regular), style: .primaryOnSurface)
            .monospaced()
    }
}

#Preview("Excluded paths") {
    ExcludedPathsEditor(
        environmentTitle: "Set by the server",
        additionalTitle: "Added by you",
        emptyTitle: "Nothing added.",
        placeholder: "/path/to/skip",
        addTitle: "Add",
        environmentPaths: ["/proc", "/sys"],
        displayedPaths: ["/mnt/cache"],
        checkedPaths: ["/mnt/cache"],
        newPath: .constant(""),
        isEnabled: true,
        onAdd: {},
        onToggle: { _ in }
    )
    .padding()
}
