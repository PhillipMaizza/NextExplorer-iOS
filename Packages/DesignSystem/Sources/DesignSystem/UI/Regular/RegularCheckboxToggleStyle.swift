import SwiftUI

private enum Constants {
    static let glyphSize: CGFloat = 9
    static let roundGlyphSize: CGFloat = .size12
}

public struct RegularCheckboxToggleStyle: ToggleStyle {
    enum Shape {
        case square
        case round
    }

    let shape: Shape

    init(shape: Shape = .square) {
        self.shape = shape
    }

    public func makeBody(configuration: Configuration) -> some View {
        RegularCheckbox(configuration: configuration, shape: shape)
    }
}

private struct RegularCheckbox: View {
    let configuration: ToggleStyleConfiguration
    let shape: RegularCheckboxToggleStyle.Shape

    private var side: CGFloat { shape == .round ? .size20 : .size16 }
    private var glyph: CGFloat { shape == .round ? Constants.roundGlyphSize : Constants.glyphSize }

    @ViewBuilder
    private var box: some View {
        switch shape {
        case .square: box(RoundedRectangle(cornerRadius: .radiusXSmall, style: .continuous))
        case .round: box(Circle())
        }
    }

    private func box(_ outline: some InsettableShape) -> some View {
        outline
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
                        .regularSquare(glyph)
                        .foregroundStyle(Color.onAccent)
                }
            }
            .regularSquare(side)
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

    static var regularRoundCheckbox: Self {
        RegularCheckboxToggleStyle(shape: .round)
    }
}

#Preview("Checkboxes") {
    @Previewable @State var isOn = true
    VStack(alignment: .leading, spacing: .space12) {
        Toggle("Apply to Subfolders", isOn: $isOn)
        Toggle("Apply to Subfolders", isOn: .constant(false))
        Toggle("Apply to Subfolders", isOn: .constant(true)).disabled(true)
        Toggle("Round", isOn: .constant(true)).toggleStyle(.regularRoundCheckbox)
    }
    .toggleStyle(.regularCheckbox)
    .padding(.space24)
    .background(Color.regularCard)
}
