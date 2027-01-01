import SwiftUI

/// The header every presented card sheet shares, modeled on the upload review sheet: a
/// leading icon in the empty state's rounded tile and a trailing circular close button on one row, with an
/// optional `.headline3` title and `message` underneath in the primary text color; only the tile takes `tone`.
///
/// Place it as the first child of the sheet's content stack; the stack's own spacing then
/// separates the header from the first field.
///
/// `closeAccessibilityLabel` defaults to the English "Close"; localized call sites pass
/// their own `L10n` string so DesignSystem stays free of an app copy dependency.
public struct DSSheetHeader: View {
    private let icon: Image
    private let title: String?
    private let titleLineLimit: Int?
    private let message: String?
    private let tone: EmptyGuideTile.Tone
    private let closeAccessibilityLabel: String
    private let onClose: (() -> Void)?
    private let back: Back?
    private let leading: AnyView?
    @Environment(\.askBeforeClosing) private var askBeforeClosing

    public struct Back {
        let accessibilityLabel: String
        let action: () -> Void

        public init(accessibilityLabel: String, action: @escaping () -> Void) {
            self.accessibilityLabel = accessibilityLabel
            self.action = action
        }
    }

    public init(
        icon: Image,
        title: String? = nil,
        titleLineLimit: Int? = 2,
        message: String? = nil,
        tone: EmptyGuideTile.Tone = .accent,
        closeAccessibilityLabel: String = "Close",
        back: Back? = nil,
        leading: AnyView? = nil,
        onClose: (() -> Void)? = nil
    ) {
        self.back = back
        self.leading = leading
        self.icon = icon
        self.title = title
        self.titleLineLimit = titleLineLimit
        self.message = message
        self.tone = tone
        self.closeAccessibilityLabel = closeAccessibilityLabel
        self.onClose = onClose
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: .space16) {
            HStack(spacing: .space8) {
                if let back {
                    DSCloseButton(
                        icon: IconKit.back,
                        accessibilityLabel: back.accessibilityLabel,
                        action: back.action
                    )
                } else if let leading {
                    leading
                } else {
                    EmptyGuideTile(icon: icon, size: EmptyGuideTile.cardSize, tone: tone)
                }

                Spacer(minLength: .space8)

                if let onClose {
                    DSCloseButton(accessibilityLabel: closeAccessibilityLabel) {
                        if let askBeforeClosing {
                            askBeforeClosing.ask(onClose)
                        } else {
                            onClose()
                        }
                    }
                }
            }

            if let title {
                VStack(alignment: .leading, spacing: .space8) {
                    Text(title)
                        .type(.headline3)
                        .foregroundStyle(Color.primaryDS)
                        .lineLimit(titleLineLimit)
                        .accessibilityAddTraits(.isHeader)
                    if let message {
                        Text(message)
                            .type(.body2(.regular), style: .secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }
}

#Preview("With title") {
    VStack(spacing: .space24) {
        DSSheetHeader(icon: IconKit.link, title: "Edit Share Link", onClose: {})
        DSSheetHeader(
            icon: IconKit.folderFill,
            title: "A rather long folder name that wraps onto a second line",
            onClose: {}
        )
    }
    .padding(.space24)
    .background(Color.backgroundPrimary)
}

#Preview("Back") {
    DSSheetHeader(icon: IconKit.plus, title: "Add Account", back: .init(accessibilityLabel: "Back") {}) {}
        .padding(.space24)
        .background(Color.backgroundPrimary)
}

#Preview("Icon only") {
    DSSheetHeader(icon: IconKit.upload, onClose: {})
        .padding(.space24)
        .background(Color.backgroundPrimary)
}
