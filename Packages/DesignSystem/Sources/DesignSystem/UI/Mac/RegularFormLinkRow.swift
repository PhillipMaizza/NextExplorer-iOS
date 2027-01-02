import SwiftUI

public struct RegularFormIconLabel: View {
    private let title: String
    private let icon: Image

    public init(_ title: String, icon: Image) {
        self.title = title
        self.icon = icon
    }

    public var body: some View {
        HStack(spacing: .space12) {
            icon
                .resizable()
                .scaledToFit()
                .regularSquare(.size16)
                .foregroundStyle(Color.primaryDS)
                .accessibilityHidden(true)
            Text(title)
        }
    }
}

public struct RegularFormLinkRow: View {
    public enum Destination {
        case inApp
        case external

        var accessory: Image {
            switch self {
            case .inApp: IconKit.chevronRight
            case .external: IconKit.externalLink
            }
        }
    }

    private let title: String
    private let icon: Image
    private let destination: Destination
    private let action: () -> Void

    public init(
        _ title: String,
        icon: Image,
        destination: Destination = .inApp,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.icon = icon
        self.destination = destination
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            FormRow {
                RegularFormIconLabel(title, icon: icon)
            } control: {
                destination.accessory
                    .resizable()
                    .scaledToFit()
                    .regularSquare(.size12)
                    .foregroundStyle(Color.secondaryDS)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(Color.regularChromeText)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(destination == .external ? .isLink : [])
    }
}

#Preview("Link rows") {
    FormPage {
        FormGroup {
            RegularFormLinkRow("Privacy Policy", icon: IconKit.shield, destination: .external) {}
            RegularFormLinkRow("Terms of Use", icon: IconKit.document) {}
        }
    }
    .previewCanvas(.settingsPane)
    .background(Color.regularCard)
}
