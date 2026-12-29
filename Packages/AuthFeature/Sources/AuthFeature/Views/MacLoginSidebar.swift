import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Constants {
    static let stepRowHeight: CGFloat = .size40
    static let linkIconSize: CGFloat = .size18
    static let iconLinkSize: CGFloat = .size44
    static let topPadding: CGFloat = .space48
    #if os(macOS)
        static let width: CGFloat = 360
        static let logoSize: CGFloat = .size64
        static var titleType: Typography.TextType {
            .display
        }
    #else
        static let width: CGFloat = 340
        static let logoSize: CGFloat = .size56
        static var titleType: Typography.TextType {
            .headline2
        }
    #endif
}

enum LoginFooterStyle {
    case rows
    case icons

    var horizontalPadding: CGFloat {
        switch self {
        case .rows: .space12
        case .icons: .zero
        }
    }

    var minWidth: CGFloat? {
        switch self {
        case .rows: nil
        case .icons: Constants.iconLinkSize
        }
    }

    var maxWidth: CGFloat? {
        switch self {
        case .rows: .infinity
        case .icons: nil
        }
    }

    var minHeight: CGFloat {
        switch self {
        case .rows: Constants.stepRowHeight
        case .icons: Constants.iconLinkSize
        }
    }

    var alignment: Alignment {
        switch self {
        case .rows: .leading
        case .icons: .center
        }
    }

    func tooltip(_ title: String) -> String {
        switch self {
        case .rows: ""
        case .icons: title
        }
    }
}

extension EnvironmentValues {
    @Entry var loginFooterStyle = LoginFooterStyle.rows
}

struct MacLoginSidebar: View {
    let currentPage: LoginFormFeature.Page
    let isDiagnosticsOffered: Bool
    let onStepSelected: (LoginFormFeature.Page) -> Void
    let onServerInfoTapped: () -> Void
    let onDiagnosticsTapped: () -> Void

    var body: some View {
        MacLoginSidebarFrame {
            LoginStepList(currentPage: currentPage, onStepSelected: onStepSelected)
        } footer: {
            MacLoginFooterLinks(
                isDiagnosticsOffered: isDiagnosticsOffered,
                onServerInfoTapped: onServerInfoTapped,
                onDiagnosticsTapped: onDiagnosticsTapped
            )
        }
    }
}

struct MacLoginSidebarFrame<Rows: View, Footer: View>: View {
    @ViewBuilder let rows: () -> Rows
    @ViewBuilder let footer: () -> Footer

    var body: some View {
        VStack(alignment: .leading, spacing: .zero) {
            IconKit.logo
                .resizable()
                .frame(width: Constants.logoSize, height: Constants.logoSize)
                .accessibilityHidden(true)
            Text(AppIdentity.name)
                .accessibilityAddTraits(.isHeader)
                .type(Constants.titleType)
                .foregroundStyle(Color.regularChromeText)
                .padding(.top, .space24)
            VStack(alignment: .leading, spacing: .space4) {
                rows()
            }
            .padding(.top, .space32)
            Spacer(minLength: .space24)
            footer()
        }
        .padding(.horizontal, .space32)
        .padding(.top, Constants.topPadding)
        .padding(.bottom, .space24)
        .frame(width: Constants.width, alignment: .leading)
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

struct MacLoginFooterLinks: View {
    let isDiagnosticsOffered: Bool
    let onServerInfoTapped: () -> Void
    let onDiagnosticsTapped: () -> Void
    @Environment(\.loginFooterStyle) private var style

    var body: some View {
        links
    }

    @ViewBuilder
    private var links: some View {
        switch style {
        case .rows:
            VStack(alignment: .leading, spacing: .space2) { rows }
        case .icons:
            VStack(spacing: .space4) { rows }
        }
    }

    @ViewBuilder
    private var rows: some View {
        MacLoginFooterLink(
            title: L10n.Login.serverInfoTitle,
            shortTitle: L10n.Login.helpShort,
            icon: IconKit.help,
            action: onServerInfoTapped
        )
        .accessibilityHint(L10n.Login.serverInfoAccessibility)
        if isDiagnosticsOffered {
            LoginDiagnosticsButton(isRow: false, onTap: onDiagnosticsTapped)
        }
    }
}

struct MacLoginFooterLink: View {
    let title: String
    let shortTitle: String
    let icon: Image
    let action: () -> Void
    @Environment(\.loginFooterStyle) private var style
    #if os(iOS)
        @Environment(\.isEnabled) private var isEnabled
    #endif
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            label
                .foregroundStyle(foreground)
                .padding(.horizontal, style.horizontalPadding)
                .frame(
                    minWidth: style.minWidth,
                    maxWidth: style.maxWidth,
                    minHeight: style.minHeight,
                    alignment: style.alignment
                )
                .background(
                    RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
                        .fill(isHovered ? Color.regularChromeHover : .clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(style.tooltip(title))
        .onHover { isHovered = $0 }
        .animation(DSMotion.quickFade, value: isHovered)
    }

    @ViewBuilder
    private var label: some View {
        let image = icon
            .resizable()
            .scaledToFit()
            .frame(width: Constants.linkIconSize, height: Constants.linkIconSize)
        switch style {
        case .rows:
            Label { Text(title).type(.body2(.regular)) } icon: { image }
        case .icons:
            VStack(spacing: .space4) {
                image
                Text(shortTitle).type(.caption(.regular))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
        }
    }

    private var foreground: Color {
        #if os(macOS)
            .regularChromeText
        #else
            isEnabled ? .regularChromeText : .secondaryDS
        #endif
    }
}

#Preview("Server step") {
    MacLoginSidebar(
        currentPage: .server,
        isDiagnosticsOffered: false,
        onStepSelected: { _ in },
        onServerInfoTapped: {},
        onDiagnosticsTapped: {}
    )
    .frame(height: 640)
    .regularChromeBackground()
}

#Preview("Footer links") {
    MacLoginFooterLinks(isDiagnosticsOffered: true, onServerInfoTapped: {}, onDiagnosticsTapped: {})
        .padding(.space24)
        .frame(width: 360)
        .regularCard()
}

#Preview("Footer links, icons") {
    MacLoginFooterLinks(isDiagnosticsOffered: false, onServerInfoTapped: {}, onDiagnosticsTapped: {})
        .environment(\.loginFooterStyle, .icons)
        .padding(.space24)
        .regularCard()
}

#Preview("Code step, dark") {
    MacLoginSidebar(
        currentPage: .secondFactor,
        isDiagnosticsOffered: false,
        onStepSelected: { _ in },
        onServerInfoTapped: {},
        onDiagnosticsTapped: {}
    )
    .frame(height: 640)
    .regularChromeBackground()
    .environment(\.colorScheme, .dark)
}
