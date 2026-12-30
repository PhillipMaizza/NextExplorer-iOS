import SwiftUI

private enum Constants {
    static let calendarWidth: CGFloat = 280
    static let besideFieldMaxWidth: CGFloat = 200
    static let focusHaloWidth: CGFloat = 3
    static let focusHaloOpacity: Double = 0.32
    static let shape = RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
}

public enum FieldSize: Sendable {
    case regular
    case compact
    case flexible
    case touch

    var height: ControlHeight? {
        switch self {
        case .regular: .large
        case .compact: .small
        case .flexible: nil
        case .touch: .xxLarge
        }
    }

    var shape: RoundedRectangle {
        let radius: CGFloat = switch self {
        case .regular, .flexible: .radiusControl
        case .compact: .radiusSmall
        case .touch: if #available(iOS 26.0, *) { .radiusMedium } else { .radiusControl }
        }
        return RoundedRectangle(cornerRadius: radius, style: .continuous)
    }

    var verticalPadding: CGFloat {
        switch self {
        case .flexible: .space4
        case .regular, .compact, .touch: .zero
        }
    }

    static var platform: FieldSize {
        #if os(iOS)
            .touch
        #else
            .regular
        #endif
    }

    static var stackedDialog: FieldSize {
        #if os(iOS)
            .touch
        #else
            .regular
        #endif
    }
}

extension EnvironmentValues {
    @Entry var fieldSize = FieldSize.platform
    @Entry var isBesideField = false
}

enum FieldState {
    case idle
    case focused
    case invalid

    init(isFocused: Bool, isInvalid: Bool) {
        self = isInvalid ? .invalid : isFocused ? .focused : .idle
    }

    func borderColor(in colorScheme: ColorScheme, contrast: ColorSchemeContrast) -> Color {
        switch self {
        case .idle where contrast == .increased: .fieldBorder
        case .idle: colorScheme == .dark ? .clear : .primaryDS.opacity(.opacityFaint)
        case .focused: .accent
        case .invalid: .negative
        }
    }

    var borderWidth: CGFloat {
        switch self {
        case .idle: .borderWidthHairline
        case .focused, .invalid: .borderWidthFocused
        }
    }
}

private struct FieldSurface<S: InsettableShape>: ViewModifier {
    let state: FieldState
    let shape: S
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        content
            .background {
                shape
                    .fill(colorScheme == .dark ? Color.buttonFill : .regularField)
                    .elevation(.lightOnly)
            }
            .background {
                if state == .focused {
                    shape.stroke(
                        Color.accent.opacity(Constants.focusHaloOpacity),
                        lineWidth: Constants.focusHaloWidth
                    )
                }
            }
            .overlay(
                shape.strokeBorder(
                    state.borderColor(in: colorScheme, contrast: contrast),
                    lineWidth: state.borderWidth
                )
            )
    }
}

extension View {
    func fieldSurface(_ state: FieldState = .idle, in shape: some InsettableShape) -> some View {
        modifier(FieldSurface(state: state, shape: shape))
    }

    func invalidFieldMark(isShown: Bool, trailing: CGFloat) -> some View {
        HStack(spacing: .zero) {
            self
            if isShown {
                IconKit.errorFill
                    .iconFrame(.size16)
                    .foregroundStyle(Color.negativeText)
                    .padding(.trailing, trailing)
                    .accessibilityHidden(true)
                    .transition(.opacity)
            }
        }
    }

    func fieldErrorBelow(_ error: String?) -> some View {
        VStack(alignment: .leading, spacing: .space8) {
            alignmentGuide(VerticalAlignment.center) { $0[VerticalAlignment.center] }
            if let error {
                DSNote(error, kind: .error)
                    .contentTransition(.opacity)
                    .regularDialogReveal()
            }
        }
        .animation(DSMotion.stateFade, value: error)
    }
}

public extension View {
    func popupsMatchFields() -> some View {
        environment(\.isBesideField, true)
    }

    func regularFieldChrome(isFocused: Bool, isInvalid: Bool = false, size: FieldSize = .regular) -> some View {
        let shape = size.shape
        return invalidFieldMark(isShown: isInvalid, trailing: .space12)
            .tint(Color.accent)
            .padding(.vertical, size.verticalPadding)
            .regularMinHeight(points: size.height?.points ?? .zero)
            .fieldSurface(FieldState(isFocused: isFocused, isInvalid: isInvalid), in: shape)
            .focusEffectDisabled()
            .regularDisabledDim()
    }
}

public struct DSPopup<Value: Hashable, Options: View>: View {
    private let title: String
    private let valueLabel: String
    @Binding private var selection: Value
    private let options: () -> Options
    private let shouldFillWidth: Bool

    public init(
        _ title: String,
        valueLabel: String,
        selection: Binding<Value>,
        shouldFillWidth: Bool = false,
        @ViewBuilder options: @escaping () -> Options
    ) {
        self.title = title
        self.valueLabel = valueLabel
        _selection = selection
        self.shouldFillWidth = shouldFillWidth
        self.options = options
    }

    public var body: some View {
        PopupMenu(title, valueLabel: valueLabel, shouldFillWidth: shouldFillWidth) {
            ForEach(subviews: options()) { option in
                if let value = option.containerValues.tag(for: Value.self) {
                    Toggle(
                        isOn: Binding(
                            get: { selection == value },
                            set: { _ in selection = value }
                        )
                    ) {
                        option
                    }
                }
            }
            .toggleStyle(.automatic)
        }
    }
}

public struct PopupMenu<Items: View>: View {
    private let title: String
    private let valueLabel: String
    private let items: () -> Items
    private let shouldFillWidth: Bool

    public init(
        _ title: String,
        valueLabel: String,
        shouldFillWidth: Bool = false,
        @ViewBuilder items: @escaping () -> Items
    ) {
        self.title = title
        self.valueLabel = valueLabel
        self.shouldFillWidth = shouldFillWidth
        self.items = items
    }

    public var body: some View {
        Menu(content: items) {
            PopupLabel(valueLabel: valueLabel, shouldFillWidth: shouldFillWidth)
        }
        .menuStyle(.button)
        .buttonStyle(DSPressableButtonStyle())
        .menuIndicator(.hidden)
        .fixedSize(horizontal: !shouldFillWidth, vertical: true)
        .accessibilityLabel(title)
        .accessibilityValue(valueLabel)
    }
}

public struct DatePopup: View {
    private let title: String
    @Binding private var date: Date
    private let range: PartialRangeFrom<Date>
    @State private var isPresented = false

    public init(_ title: String, date: Binding<Date>, in range: PartialRangeFrom<Date>) {
        self.title = title
        _date = date
        self.range = range
    }

    public var body: some View {
        Button {
            isPresented.toggle()
        } label: {
            PopupLabel(
                valueLabel: date.formatted(date: .abbreviated, time: .shortened),
                shouldFillWidth: false
            )
        }
        .buttonStyle(.plain)
        .fixedSize()
        .accessibilityLabel(title)
        .accessibilityValue(date.formatted(date: .long, time: .shortened))
        .dsPopover(isPresented: $isPresented, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: .space12) {
                MonthCalendar(selection: $date, minimum: range.lowerBound)
                DatePicker(title, selection: $date, in: range, displayedComponents: .hourAndMinute)
                    .timeFieldStyle()
            }
            .labelsHidden()
            .tint(Color.accent)
            .regularWidth(Constants.calendarWidth)
            .padding(.space16)
        }
    }
}

@MainActor
private extension DatePicker {
    func timeFieldStyle() -> some View {
        #if os(macOS)
            datePickerStyle(.stepperField)
        #else
            datePickerStyle(.compact)
        #endif
    }
}

private struct PopupLabel: View {
    @Environment(\.isRegularLayout) private var isRegularLayout
    @Environment(\.isBesideField) private var isBesideField
    @Environment(\.fieldSize) private var fieldSize
    @Environment(\.isEnabled) private var isEnabled
    let valueLabel: String
    let shouldFillWidth: Bool

    private var shape: RoundedRectangle {
        isBesideField ? fieldSize.shape : Constants.shape
    }

    var body: some View {
        HStack(spacing: .space8) {
            Text(valueLabel)
                .type(.body2(.regular), style: isEnabled ? .primaryOnSurface : .secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: shouldFillWidth ? .infinity : nil, alignment: .leading)
            IconKit.chevronUpDown
                .imageScale(.small)
                .foregroundStyle(Color.secondaryDS)
                .accessibilityHidden(true)
        }
        .padding(.leading, isRegularLayout ? .space16 : .space12)
        .padding(.trailing, isRegularLayout ? .space12 : .space8)
        .frame(maxWidth: isBesideField && !shouldFillWidth ? Constants.besideFieldMaxWidth : nil)
        .regularMinHeight(isBesideField ? fieldSize.height ?? .regular : .regular)
        .fieldSurface(in: shape)
        .contentShape(shape)
        .dsMinimumHitTarget()
    }
}

#Preview("Date popup") {
    DatePopup(
        "Expires",
        date: .constant(Date(timeIntervalSinceReferenceDate: 815_000_000)),
        in: Date.distantPast...
    )
    .padding(.space24)
}

#Preview("Field and popup") {
    HStack(spacing: .space8) {
        DSTextField("Search", text: .constant(""), prompt: "A name or a path")
            .previewCanvasWidth(.control)
        DSPopup("Kind", valueLabel: "Any kind", selection: .constant(0)) {
            Text(verbatim: "Any kind").tag(0)
            Text(verbatim: "Uploaded").tag(1)
        }
        DSPopup("Outcome", valueLabel: "Any outcome", selection: .constant(0)) {
            Text(verbatim: "Any outcome").tag(0)
        }
        .disabled(true)
    }
    .popupsMatchFields()
    .environment(\.fieldSize, .regular)
    .padding()
    .background(Color.regularCard)
}

public struct DSValueToggle: View {
    private let title: String
    private let isOn: Bool
    private let onChange: @MainActor (Bool) -> Void

    public init(_ title: String, isOn: Bool, onChange: @escaping @MainActor (Bool) -> Void) {
        self.title = title
        self.isOn = isOn
        self.onChange = onChange
    }

    public var body: some View {
        Toggle(title, isOn: Binding(get: { isOn }, set: onChange))
    }
}
