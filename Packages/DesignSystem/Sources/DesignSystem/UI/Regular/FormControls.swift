import SwiftUI

private enum Constants {
    static let calendarWidth: CGFloat = 280
    static let focusHaloWidth: CGFloat = 3
    static let focusHaloOpacity: Double = 0.32
    static let shape = RoundedRectangle(cornerRadius: .radiusSmall, style: .continuous)
}

public struct RegularTextField: View {
    private let title: String
    @Binding private var text: String
    private let prompt: String?
    private let isInvalid: Bool
    @FocusState private var isFocused: Bool
    @Environment(\.fieldSize) private var fieldSize

    public init(_ title: String, text: Binding<String>, prompt: String? = nil, isInvalid: Bool = false) {
        self.title = title
        _text = text
        self.prompt = prompt
        self.isInvalid = isInvalid
    }

    public var body: some View {
        TextField(title, text: $text, prompt: prompt.map { Text($0).foregroundStyle(Color.macChromeSecondary) })
            .textFieldStyle(.plain)
            .labelsHidden()
            .type(.body2(.regular))
            .focused($isFocused)
            .padding(.horizontal, .space12)
            .macFieldChrome(isFocused: isFocused, isInvalid: isInvalid, size: fieldSize)
    }
}

public enum FieldSize: Sendable {
    case regular
    case compact
    case flexible
    case touch

    var height: ControlHeight? {
        switch self {
        case .regular: .medium
        case .compact: .small
        case .flexible: nil
        case .touch: .xLarge
        }
    }

    var verticalPadding: CGFloat {
        switch self {
        case .flexible: .space4
        case .regular, .compact, .touch: .zero
        }
    }

    static var stackedDialog: FieldSize {
        #if os(iOS)
            .touch
        #else
            .regular
        #endif
    }
}

public extension EnvironmentValues {
    @Entry var fieldSize = FieldSize.regular
}

public extension View {
    func macFieldChrome(isFocused: Bool, isInvalid: Bool = false, size: FieldSize = .regular) -> some View {
        let ring = isInvalid ? Color.negative : Color.accentText
        return tint(Color.accent)
            .padding(.vertical, size.verticalPadding)
            .macMinHeight(points: size.height?.points ?? .zero)
            .background(Constants.shape.fill(Color.macField))
            .background(
                Constants.shape
                    .stroke(
                        (isInvalid ? Color.negative : Color.accent).opacity(Constants.focusHaloOpacity),
                        lineWidth: Constants.focusHaloWidth
                    )
                    .opacity(isFocused && !isInvalid ? 1 : 0)
            )
            .overlay(
                Constants.shape.strokeBorder(
                    isInvalid || isFocused ? ring : .macLine,
                    lineWidth: .borderWidthHairline
                )
            )
            .focusEffectDisabled()
            .macDisabledDim()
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
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize(horizontal: !shouldFillWidth, vertical: true)
        .macDisabledDim()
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
            .frame(width: Constants.calendarWidth)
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
    let valueLabel: String
    let shouldFillWidth: Bool

    var body: some View {
        HStack(spacing: .space8) {
            Text(valueLabel)
                .type(.body2(.regular))
                .lineLimit(1)
                .truncationMode(.head)
                .frame(maxWidth: shouldFillWidth ? .infinity : nil, alignment: .leading)
            IconKit.chevronUpDown
                .imageScale(.small)
                .foregroundStyle(Color.macChromeSecondary)
                .accessibilityHidden(true)
        }
        .padding(.leading, isRegularLayout ? .space16 : .space12)
        .padding(.trailing, isRegularLayout ? .space12 : .space8)
        .macMinHeight(.regular)
        .background(Constants.shape.fill(Color.macField))
        .overlay(Constants.shape.strokeBorder(Color.macLine, lineWidth: .borderWidthHairline))
        .contentShape(Constants.shape)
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
        RegularTextField("Search", text: .constant(""), prompt: "A name or a path")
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
    .padding()
    .background(Color.macCard)
}
