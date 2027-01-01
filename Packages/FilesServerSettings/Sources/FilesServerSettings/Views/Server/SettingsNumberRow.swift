import DesignSystem
import FilesSupport
import Localization
import SwiftUI

private enum Metrics {
    static let iconSize: CGFloat = .size20
}

public struct SettingsNumberRow: View {
    let title: String
    let footer: String?
    let icon: Image?
    let unit: SettingsUnit?
    let range: ClosedRange<Int>
    let step: Int
    let value: Int
    let onChange: @MainActor (Int) -> Void
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    public init(
        title: String,
        footer: String? = nil,
        icon: Image? = nil,
        unit: SettingsUnit? = nil,
        range: ClosedRange<Int>,
        step: Int = 1,
        value: Int,
        onChange: @escaping @MainActor (Int) -> Void
    ) {
        self.title = title
        self.footer = footer
        self.icon = icon
        self.unit = unit
        self.range = range
        self.step = step
        self.value = value
        self.onChange = onChange
    }

    public var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .trailing, spacing: .space8) {
                heading
                button
            }
        } else {
            HStack(spacing: RowMetrics.iconSpacing) {
                heading
                button
            }
        }
    }

    private var heading: some View {
        HStack(spacing: RowMetrics.iconSpacing) {
            if let icon {
                icon
                    .resizable().scaledToFit()
                    .foregroundStyle(Color.secondaryDS)
                    .frame(width: Metrics.iconSize, height: Metrics.iconSize)
                    .frame(minWidth: RowMetrics.iconColumn)
            }
            VStack(alignment: .leading, spacing: .space4) {
                Text(title).type(.body2(.regular), style: .primaryOnSurface)
                if let footer {
                    Text(footer).type(.body3(.regular), style: .secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var button: some View {
        NumberButton(
            label: title,
            value: value,
            unit: unit?.text(for: value, locale: locale),
            valueText: SettingsUnit.amount(value, unit, locale: locale),
            limits: SettingsUnit.limits(range, unit, locale: locale),
            range: range,
            step: step,
            onChange: onChange
        )
    }
}

#Preview {
    Card {
        SettingsNumberRow(
            title: "Max size",
            footer: "In pixels.",
            icon: IconKit.resize,
            unit: .pixels,
            range: 1 ... 90,
            value: 10
        ) { _ in }
    }
    .padding()
}
