import Localization
import SwiftUI

private enum Metrics {
    static let fieldHeight: CGFloat = .size48
    static let iconSize: CGFloat = .iconSmall
    static let checkmarkSize: CGFloat = .iconXSmall
    static let copyHitSize: CGFloat = .size36
    static let padding: CGFloat = .space12
}

public struct DSCopyField: View {
    let value: String
    let isCopied: Bool
    let onCopy: () -> Void

    public init(value: String, isCopied: Bool, onCopy: @escaping () -> Void) {
        self.value = value
        self.isCopied = isCopied
        self.onCopy = onCopy
    }

    private var iconSide: CGFloat { isCopied ? Metrics.checkmarkSize : Metrics.iconSize }

    public var body: some View {
        HStack(spacing: .space8) {
            Text(value)
                .type(.body3(.regular), style: .secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onCopy) {
                (isCopied ? IconKit.checkmark : IconKit.copy)
                    .resizable()
                    .scaledToFit()
                    .fontWeight(isCopied ? .heavy : .regular)
                    .foregroundStyle(isCopied ? Color.positive : Color.accent)
                    .frame(width: iconSide, height: iconSide)
                    .frame(width: Metrics.copyHitSize, height: Metrics.copyHitSize)
                    .contentShape(Rectangle())
            }
            .buttonStyle(DSPressableButtonStyle())
            .accessibilityLabel(isCopied ? L10n.Common.copied : L10n.Common.copy)
        }
        .padding(.leading, Metrics.padding)
        .padding(.trailing, .space4)
        .frame(height: Metrics.fieldHeight)
        .background(RoundedRectangle(cornerRadius: .radiusControl).fill(Color.backgroundSecondary))
    }
}

#Preview("Copy field") {
    VStack(spacing: .space12) {
        DSCopyField(value: "https://files.example.com/s/4f9a2c", isCopied: false, onCopy: {})
        DSCopyField(value: "https://files.example.com/s/4f9a2c", isCopied: true, onCopy: {})
    }
    .padding(.space16)
}
