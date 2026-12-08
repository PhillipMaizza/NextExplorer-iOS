import SwiftUI

private enum Constants {
    static let glyphSize: CGFloat = 9
}

public struct RegularCheckboxToggleStyle: ToggleStyle {
    public enum Shape {
        case square
        case round
    }

    let shape: Shape

    public init(shape: Shape = .square) {
        self.shape = shape
    }

    public func makeBody(configuration: Configuration) -> some View {
        RegularCheckbox(configuration: configuration, shape: shape)
    }
}

private struct RegularCheckbox: View {
    let configuration: ToggleStyleConfiguration
    let shape: RegularCheckboxToggleStyle.Shape

    @ViewBuilder
    private var box: some View {
        switch shape {
        case .square: box(RoundedRectangle(cornerRadius: .radiusXSmall, style: .continuous))
        case .round: box(Circle())
        }
    }

    private func box(_ outline: some InsettableShape) -> some View {
        outline
            .fill(configuration.isOn ? Color.accent : Color.macField)
            .overlay(outline.strokeBorder(
                configuration.isOn ? Color.clear : Color.macLine,
                lineWidth: .borderWidthHairline
            ))
            .overlay {
                if configuration.isOn {
                    IconKit.checkmark
                        .resizable()
                        .scaledToFit()
                        .fontWeight(.bold)
                        .frame(width: Constants.glyphSize, height: Constants.glyphSize)
                        .foregroundStyle(Color.onAccent)
                }
            }
            .frame(width: .size16, height: .size16)
    }

    var body: some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: .space8) {
                box
                configuration.label
                    .type(.body2(.regular))
                    .foregroundStyle(Color.macChromeText)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .macDisabledDim()
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }
}

public extension ToggleStyle where Self == RegularCheckboxToggleStyle {
    static var macCheckbox: Self {
        RegularCheckboxToggleStyle()
    }

    static var macRoundCheckbox: Self {
        RegularCheckboxToggleStyle(shape: .round)
    }
}

#Preview("Checkboxes") {
    @Previewable @State var isOn = true
    VStack(alignment: .leading, spacing: .space12) {
        Toggle("Apply to Subfolders", isOn: $isOn)
        Toggle("Apply to Subfolders", isOn: .constant(false))
        Toggle("Apply to Subfolders", isOn: .constant(true)).disabled(true)
        Toggle("Round", isOn: .constant(true)).toggleStyle(.macRoundCheckbox)
    }
    .toggleStyle(.macCheckbox)
    .padding(.space24)
    .background(Color.macCard)
}
