import SwiftUI

public struct RegularTransferStatus: View {
    let fileName: String?
    let timeLeft: String?
    let fraction: Double?
    let tint: Color
    let showsLabel: Bool

    public init(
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

    public var body: some View {
        VStack(alignment: .leading, spacing: .space8) {
            if let fileName {
                HStack(alignment: .firstTextBaseline, spacing: .space12) {
                    Text(fileName)
                        .type(.body3(.regular))
                        .foregroundStyle(Color.secondaryDS)
                        .lineLimit(2)
                        .truncationMode(.middle)
                    Spacer(minLength: .zero)
                    if showsLabel, timeLeft != nil || fraction != nil {
                        RegularTransferProgressLabel(timeLeft: timeLeft, fraction: fraction)
                    }
                }
            }
            RegularProgressBar(value: fraction, tint: tint)
            if fileName == nil, showsLabel, timeLeft != nil || fraction != nil {
                RegularTransferProgressLabel(timeLeft: timeLeft, fraction: fraction)
            }
        }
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
