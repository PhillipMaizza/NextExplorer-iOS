import CoreModels
import Localization
import SampleData
import SwiftUI

private enum Metrics {
    static let shape = RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
    static let copiedHold: Duration = .milliseconds(1500)
    static let singleLineScale: CGFloat = 0.5
}

public struct CopyField: View {
    public enum Lines {
        case wrapped
        case single

        var limit: Int? {
            switch self {
            case .wrapped: nil
            case .single: 1
            }
        }

        var minimumScale: CGFloat {
            switch self {
            case .wrapped: 1
            case .single: Metrics.singleLineScale
            }
        }
    }

    private let text: AttributedString
    private let copyLabel: String
    private let copiedLabel: String
    private let isCopied: Bool?
    private let lines: Lines
    private let onCopy: (() -> Void)?
    @State private var hasJustCopied = false

    public init(
        _ text: AttributedString,
        copyLabel: String = L10n.Common.copy,
        copiedLabel: String = L10n.Common.copied,
        isCopied: Bool? = nil,
        lines: Lines = .wrapped,
        onCopy: (() -> Void)? = nil
    ) {
        self.text = text
        self.copyLabel = copyLabel
        self.copiedLabel = copiedLabel
        self.isCopied = isCopied
        self.lines = lines
        self.onCopy = onCopy
    }

    public init(
        _ text: String,
        copyLabel: String = L10n.Common.copy,
        copiedLabel: String = L10n.Common.copied,
        isCopied: Bool? = nil,
        lines: Lines = .wrapped,
        onCopy: (() -> Void)? = nil
    ) {
        self.init(
            AttributedString(text),
            copyLabel: copyLabel,
            copiedLabel: copiedLabel,
            isCopied: isCopied,
            lines: lines,
            onCopy: onCopy
        )
    }

    private var showsTick: Bool { isCopied ?? hasJustCopied }

    public var body: some View {
        HStack(alignment: .center, spacing: .space8) {
            Text(text)
                .type(.body3(.regular))
                .monospaced()
                .textSelection(.enabled)
                .lineLimit(lines.limit)
                .minimumScaleFactor(lines.minimumScale)
                .truncationMode(.middle)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .environment(\.layoutDirection, .leftToRight)
            if let onCopy {
                Button {
                    onCopy()
                    withAnimation(DSMotion.listDiff) { hasJustCopied = true }
                } label: {
                    EmptyGuideTile(
                        icon: showsTick ? IconKit.copied : IconKit.copy,
                        size: .size32,
                        tone: showsTick ? .positive : .accent
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(DSPressableButtonStyle())
                .accessibilityLabelWithTooltip(showsTick ? copiedLabel : copyLabel)
            }
        }
        .padding(.leading, .space12)
        .padding(.trailing, .space8)
        .padding(.vertical, .space12)
        .fieldSurface(in: Metrics.shape)
        .onChange(of: text) { hasJustCopied = false }
        .task(id: hasJustCopied) {
            guard hasJustCopied, await (try? DSMotion.waitForStep(Metrics.copiedHold)) != nil else { return }
            withAnimation(DSMotion.listDiff) { hasJustCopied = false }
        }
    }
}

#Preview("Copy field") {
    VStack(spacing: .space16) {
        CopyField("https://cloud.example.com/share/k29fa", copyLabel: L10n.Common.copy) {}
        CopyField(SampleSecret.totp, copyLabel: L10n.Common.copy) {}
        CopyField(SampleSecret.totp, isCopied: true) {}
    }
    .padding(.space24)
    .previewCanvasWidth(.control)
    .regularCard()
}
