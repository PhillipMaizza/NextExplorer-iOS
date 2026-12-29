import SwiftUI

private enum Constants {
    static let glyphSize: CGFloat = 9
    static let side: CGFloat = .size16
}

public struct RegularCheckboxToggleStyle: ToggleStyle {
    public func makeBody(configuration: Configuration) -> some View {
        RegularCheckbox(configuration: configuration)
    }
}

private struct RegularCheckbox: View {
    let configuration: ToggleStyleConfiguration

    private var box: some View {
        let outline = RoundedRectangle(cornerRadius: .radiusXSmall, style: .continuous)
        return outline
            .fill(configuration.isOn ? Color.accent : Color.regularField)
            .overlay(outline.strokeBorder(
                configuration.isOn ? Color.clear : Color.fieldBorder,
                lineWidth: .borderWidthHairline
            ))
            .overlay {
                if configuration.isOn {
                    IconKit.checkmark
                        .resizable()
                        .scaledToFit()
                        .fontWeight(.bold)
                        .regularSquare(Constants.glyphSize)
                        .foregroundStyle(Color.onAccent)
                }
            }
            .regularSquare(Constants.side)
    }

    var body: some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: .space8) {
                box
                configuration.label
                    .type(.body2(.regular))
                    .foregroundStyle(Color.regularChromeText)
            }
            .contentShape(Rectangle())
            .dsMinimumHitTarget()
        }
        .buttonStyle(DSPressableButtonStyle())
        .regularDisabledDim()
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }
}

public extension ToggleStyle where Self == RegularCheckboxToggleStyle {
    static var regularCheckbox: Self {
        RegularCheckboxToggleStyle()
    }
}

#Preview("Checkboxes") {
    @Previewable @State var isOn = true
    VStack(alignment: .leading, spacing: .space12) {
        Toggle("Apply to Subfolders", isOn: $isOn)
        Toggle("Apply to Subfolders", isOn: .constant(false))
        Toggle("Apply to Subfolders", isOn: .constant(true)).disabled(true)
    }
    .toggleStyle(.regularCheckbox)
    .padding(.space24)
    .background(Color.regularCard)
}
