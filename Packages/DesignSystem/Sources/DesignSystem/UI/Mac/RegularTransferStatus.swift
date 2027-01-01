import SwiftUI

struct RegularTransferStatus: View {
    let fileName: String?
    let timeLeft: String?
    let fraction: Double?
    let tint: Color
    let showsLabel: Bool

    init(
        fileName: String?,
        timeLeft: String?,
        fraction: Double?,
        tint: Color = .positive,
        showsLabel: Bool = true
    ) {
        self.fileName = fileName
        self.timeLeft = timeLeft
        self.fraction = fraction
        self.tint = tint
        self.showsLabel = showsLabel
    }

    var body: some View {
        VStack(alignment: .leading, spacing: .space8) {
            if let fileName {
                HStack(alignment: .lastTextBaseline, spacing: .space12) {
                    Text(fileName)
                        .type(.body3(.regular))
                        .foregroundStyle(Color.secondaryDS)
                        .lineLimit(2)
                        .truncationMode(.middle)
                    Spacer(minLength: .zero)
                    if showsLabel, let fraction {
                        RegularTransferPercent(fraction: fraction)
                    }
                }
            }
            RegularProgressBar(value: fraction, tint: tint)
            if fileName != nil, showsLabel, let timeLeft {
                Text(timeLeft)
                    .type(.caption(.regular), style: .secondary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            if fileName == nil, showsLabel, timeLeft != nil || fraction != nil {
                RegularTransferProgressLabel(timeLeft: timeLeft, fraction: fraction)
            }
        }
    }
}

struct RegularTransferPercent: View {
    let fraction: Double

    var body: some View {
        let percent = fraction.formatted(.percent.precision(.fractionLength(0)))
        Text(percent)
            .type(.body3(.semibold))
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
    RegularTransferStatus(fileName: "brief-v2.pdf", timeLeft: "12s left", fraction: 0.45)
        .frame(width: 300)
        .padding(.space40)
        .background(Color.regularChrome)
}

#Preview("Long name, no estimate yet") {
    RegularTransferStatus(
        fileName: "quarterly-report-final-version-with-appendix.pdf",
        timeLeft: nil,
        fraction: 0.02
    )
    .frame(width: 300)
    .padding(.space40)
    .background(Color.regularChrome)
}

#Preview("Preparing") {
    RegularTransferStatus(fileName: nil, timeLeft: nil, fraction: nil)
        .frame(width: 300)
        .padding(.space40)
        .background(Color.regularChrome)
}
