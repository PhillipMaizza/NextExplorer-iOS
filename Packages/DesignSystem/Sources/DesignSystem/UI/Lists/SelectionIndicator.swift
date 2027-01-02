import SwiftUI

private enum Constants {
    /// Bounce playback speed on select/deselect; >1 makes the pop snappier.
    static let bounceSpeed: Double = 1.8
    /// How small a row's circle shrinks as it leaves, while its column narrows to nothing.
    static let hiddenScale: CGFloat = 0.5
}

/// The circular selection glyph shown on the leading edge of a row (or a grid cell overlay)
/// while a list is in multi select mode: a filled accent checkmark when selected, a hollow
/// secondary ring when not, with a bounce on change and a scale/opacity transition on
/// insertion. Shared by the browse, favorites and downloads lists and the share user pickers.
public struct DSSelectionIndicator: View {
    public enum Mark {
        case check
        case radio
        case square

        var renderingMode: SymbolRenderingMode {
            switch self {
            case .radio: .monochrome
            case .check, .square: .palette
            }
        }

        var selectedColor: Color {
            switch self {
            case .radio: .accentText
            case .check, .square: .onAccent
            }
        }
    }

    private let isSelected: Bool
    private let mark: Mark
    private let size: CGFloat

    public init(isSelected: Bool, mark: Mark = .check, size: CGFloat = .size20) {
        self.isSelected = isSelected
        self.mark = mark
        self.size = size
    }

    private var icon: Image {
        switch (isSelected, mark) {
        case (false, .square): IconKit.squareUnselected
        case (false, _): IconKit.radioUnselected
        case (true, .square): IconKit.checkmarkSquareFill
        case (true, .check): IconKit.checkmarkCircleFill
        case (true, .radio): IconKit.radioSelected
        }
    }

    public var body: some View {
        icon
            .resizable()
            .scaledToFit()
            .symbolRenderingMode(mark.renderingMode)
            .foregroundStyle(isSelected ? mark.selectedColor : Color.fieldBorder, Color.accent)
            .frame(width: size, height: size)
            .symbolEffect(.bounce, options: .speed(Constants.bounceSpeed), value: isSelected)
            .transition(.scale.combined(with: .opacity))
            .accessibilityHidden(true)
    }
}

public extension View {
    func accentCheckmark() -> some View {
        symbolRenderingMode(.palette).foregroundStyle(Color.onAccent, Color.accent)
    }

    /// A list row's selection circle on its leading edge. It is always part of the row, only
    /// narrowed to nothing outside select mode, so entering it slides the row over instead of
    /// rebuilding the row, which made the list flash.
    func dsListSelection(isSelecting: Bool, isSelected: Bool) -> some View {
        modifier(ListSelectionModifier(isSelecting: isSelecting, isSelected: isSelected))
    }
}

private struct ListSelectionModifier: ViewModifier {
    let isSelecting: Bool
    let isSelected: Bool
    @Environment(\.areSelectionIndicatorsShown) private var indicatorsShown

    /// Seeded from `isSelecting`, so a row that appears while selecting has its circle from its first
    /// frame instead of sliding it in.
    init(isSelecting: Bool, isSelected: Bool) {
        self.isSelecting = isSelecting
        self.isSelected = isSelected
        _isShown = State(initialValue: isSelecting)
    }

    /// The row's own copy, animated from inside the cell: a List applies a row's new input as a
    /// plain cell update, so an animation that comes with the input never reaches the circle.
    @State private var isShown = false

    func body(content: Content) -> some View {
        HStack(spacing: isShown ? .space12 : 0) {
            // Shrunk and faded rather than clipped: a clip cut the select bounce square.
            DSSelectionIndicator(isSelected: isSelected)
                .scaleEffect(isShown ? 1 : Constants.hiddenScale, anchor: .leading)
                .opacity(isShown ? 1 : 0)
                .frame(width: isShown ? .size20 : 0, alignment: .leading)
            content
        }
        .onAppear { isShown = indicatorsShown ?? isSelecting }
        .onChange(of: indicatorsShown ?? isSelecting) { _, isShown in
            withAnimation(DSMotion.selectModeStep) { self.isShown = isShown }
        }
    }
}

#Preview {
    HStack(spacing: .space16) {
        DSSelectionIndicator(isSelected: true)
        DSSelectionIndicator(isSelected: false)
        DSSelectionIndicator(isSelected: true, size: .size16)
    }
    .padding()
    .background(Color.backgroundPrimary)
}
