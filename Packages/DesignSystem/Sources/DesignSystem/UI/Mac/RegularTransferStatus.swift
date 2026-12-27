import SwiftUI

private enum Metrics {
    static let messageLines = 2
}

struct RegularTransferStatus: View {
    let progress: DSToastMessage.Transfer.Progress

    var body: some View {
        VStack(alignment: .leading, spacing: .space8) {
            if let fileName = progress.fileName {
                HStack(alignment: .lastTextBaseline, spacing: .space12) {
                    Text(fileName)
                        .type(.body3(.regular))
                        .foregroundStyle(Color.secondaryDS)
                        .lineLimit(Metrics.messageLines)
                        .truncationMode(.middle)
                    Spacer(minLength: .zero)
                    if let fraction = progress.fraction {
                        RegularTransferPercent(fraction: fraction)
                    }
                }
            } else if let fraction = progress.fraction {
                RegularTransferPercent(fraction: fraction, type: .caption(.bold))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            DSProgressBar(value: progress.fraction)
            if let timeLeft = progress.timeLeft {
                Text(timeLeft)
                    .type(.caption(.regular), style: .secondary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: progress.fileName == nil ? .leading : .trailing)
            }
        }
    }
}

struct RegularTransferPercent: View {
    let fraction: Double
    var type: Typography.TextType = .body3(.semibold)

    var body: some View {
        let percent = fraction.formatted(.percent.precision(.fractionLength(0)))
        Text(percent)
            .type(type)
            .monospacedDigit()
            .rollingNumber(percent)
            .foregroundStyle(Color.primaryDS)
            .fixedSize()
    }
}

public struct RegularTransferProgressLabel: View {
    let timeLeft: String?
    let fraction: Double?

    public init(timeLeft: String?, fraction: Double?) {
        self.timeLeft = timeLeft
        self.fraction = fraction
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: .space8) {
            if let timeLeft {
                Text(timeLeft)
                    .lineLimit(1)
            }
            if let fraction {
                Text(fraction.formatted(.percent.precision(.fractionLength(0))))
                    .monospacedDigit()
                    .rollingNumber(fraction.formatted(.percent.precision(.fractionLength(0))))
                    .foregroundStyle(Color.primaryDS)
            }
        }
        .type(.body3(.regular))
        .foregroundStyle(Color.secondaryDS)
        .fixedSize()
    }
}

#Preview("Uploading") {
    RegularTransferStatus(progress: .init(fraction: 0.45, fileName: "brief-v2.pdf", timeLeft: "12s left"))
        .frame(width: 300)
        .padding(.space40)
        .background(Color.regularChrome)
}

#Preview("Long name, no estimate yet") {
    RegularTransferStatus(progress: .init(
        fraction: 0.02,
        fileName: "quarterly-report-final-version-with-appendix.pdf",
        timeLeft: nil
    ))
    .frame(width: 300)
    .padding(.space40)
    .background(Color.regularChrome)
}

#Preview("Preparing") {
    RegularTransferStatus(progress: .init(fraction: nil, fileName: nil, timeLeft: nil))
        .frame(width: 300)
        .padding(.space40)
        .background(Color.regularChrome)
}
