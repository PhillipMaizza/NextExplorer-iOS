import SwiftUI

public extension EnvironmentValues {
    @Entry var macInsetFill = Color.macRow
}

public extension View {
    func macSheetSurface() -> some View {
        presentationBackground(Color.macCard)
    }
}

public struct DSNote: View {
    public enum Kind: Sendable {
        case error
        case warning
        case info
    }

    private let text: String
    private let kind: Kind
    private let title: String?
    private let icon: Image?
    private let action: (title: String, run: () -> Void)?

    public init(
        _ text: String,
        kind: Kind,
        title: String? = nil,
        icon: Image? = nil,
        actionTitle: String? = nil,
        action: @escaping () -> Void = {}
    ) {
        self.text = text
        self.kind = kind
        self.title = title
        self.icon = icon
        self.action = actionTitle.map { ($0, action) }
    }

    public var body: some View {
        HStack(alignment: title == nil ? .center : .firstTextBaseline, spacing: .space8) {
            (icon ?? kind.icon)
                .iconFrame(.iconSmall)
                .foregroundStyle(kind.tint)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: .space4) {
                if let title {
                    Text(title).type(.body2(.semibold))
                }
                Text(text)
                    .type(.body3(.regular), style: title == nil ? .primaryOnSurface : .secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let action {
                Button(action.title, action: action.run)
                    .buttonStyle(.macDS(.primary, size: .small))
                    .fixedSize()
            }
        }
        .padding(.space12)
        .background(
            RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
                .fill(kind.tint.opacity(.opacityTint))
        )
        .accessibilityElement(children: action == nil ? .combine : .contain)
    }
}

extension DSNote.Kind {
    var icon: Image {
        switch self {
        case .error: IconKit.errorFill
        case .warning: IconKit.warningFill
        case .info: IconKit.infoFill
        }
    }

    var tint: Color {
        switch self {
        case .error: .negative
        case .warning: .attention
        case .info: .macTagBlue
        }
    }
}

#Preview("Notes") {
    VStack(spacing: .space12) {
        DSNote("Could not reach that server. Check the address and try again.", kind: .error)
        DSNote("This connection isn't encrypted. Your password is sent in the clear.", kind: .warning)
        DSNote("Add a port (e.g. :3000).", kind: .info)
    }
    .padding(.space24)
}

#Preview("Note with an action") {
    DSNote(
        "This account is locked. Account and server settings come back after you sign in again.",
        kind: .warning,
        actionTitle: "Show Lock Screen"
    ) {}
        .padding(.space24)
}

#Preview("Notes in a card") {
    VStack(spacing: .space12) {
        DSNote("Could not reach that server. Check the address and try again.", kind: .error)
        DSNote("Add a port (e.g. :3000).", kind: .info)
    }
    .padding(.space24)
    .frame(width: FormSheetMetrics.width)
    .macCard()
}

#Preview("Notes in a sheet") {
    DSNote("That code is not right.", kind: .error)
        .padding(.space24)
        .frame(width: FormSheetMetrics.width)
        .macSheetSurface()
        .background(Color.macRow)
}
