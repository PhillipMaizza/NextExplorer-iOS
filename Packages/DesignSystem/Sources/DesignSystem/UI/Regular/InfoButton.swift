import Localization
import SwiftUI

private enum Constants {
    static let iconSize: CGFloat = 13
    static let popoverWidth: CGFloat = 260
}

public struct InfoButton: View {
    private let lines: [String]
    @State private var isPresented = false

    public init(_ lines: String...) {
        self.lines = lines
    }

    init(lines: [String]) {
        self.lines = lines
    }

    public var body: some View {
        Button { isPresented.toggle() } label: {
            IconKit.info
                .resizable()
                .scaledToFit()
                .regularSquare(Constants.iconSize)
                .foregroundStyle(Color.secondaryDS)
                .glowsWhenRedacted()
                .padding(.space2)
                .contentShape(Rectangle())
                .dsMinimumHitTarget()
        }
        .buttonStyle(DSPressableButtonStyle())
        .accessibilityLabel(L10n.Common.moreInfo)
        .help(text)
        .infoPopover(isPresented: $isPresented, text: text)
    }

    private var text: String {
        lines.joined(separator: "\n\n")
    }
}

public extension View {
    func infoPopover(
        isPresented: Binding<Bool>,
        attachmentAnchor: PopoverAttachmentAnchor = .rect(.bounds),
        text: String
    ) -> some View {
        dsPopover(isPresented: isPresented, attachmentAnchor: attachmentAnchor, arrowEdge: .bottom) {
            Text(text)
                .type(.body3(.regular))
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: Constants.popoverWidth, alignment: .leading)
                .padding(.space12)
        }
    }
}

public struct DSHelpLabel: View {
    private let title: String
    private let help: String
    @State private var isPresented = false

    public init(_ title: String, help: String) {
        self.title = title
        self.help = help
    }

    public var body: some View {
        Button { isPresented = true } label: {
            HStack(spacing: .space4) {
                DSFieldLabel(title)
                IconKit.help
                    .iconFrame(.size12)
                    .foregroundStyle(Color.secondaryDS)
                    .infoPopover(isPresented: $isPresented, attachmentAnchor: .point(.leading), text: help)
            }
        }
        .buttonStyle(DSPressableButtonStyle())
        .accessibilityHint(help)
    }
}

public struct InfoLabel: View {
    private let title: String
    private let info: [String]

    public init(_ title: String, info: String...) {
        self.title = title
        self.info = info
    }

    public var body: some View {
        HStack(spacing: .space4) {
            Text(title)
            InfoButton(lines: info)
        }
    }
}

#Preview("Help label") {
    DSHelpLabel("Password", help: "Enter your password to create a token.")
        .padding()
        .previewCanvas(.control)
        .background(Color.regularCard)
}

#Preview("Info button") {
    VStack(alignment: .leading, spacing: .space16) {
        InfoLabel("Retention (days)", info: "From 1 to 3650 days.")
        InfoButton("Each volume keeps its trash in a hidden folder.", "Deleting never copies anything.")
    }
    .padding()
    .previewCanvas(.control)
    .background(Color.regularCard)
}
