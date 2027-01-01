import CoreModels
import SwiftUI

private enum Constants {
    static let shadowRadius: CGFloat = 1.5
    static let shadowOffset: CGFloat = 1
}

public extension View {
    func regularCard() -> some View {
        clipShape(RoundedRectangle(cornerRadius: .radiusCard, style: .continuous))
            .background(
                RoundedRectangle(cornerRadius: .radiusCard, style: .continuous)
                    .fill(Color.regularCard)
                    .shadow(color: .regularCardShadow, radius: Constants.shadowRadius, y: Constants.shadowOffset)
            )
    }

    func regularOutlinedRows(radius: CGFloat, fill: Color = .regularRow) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(shape.fill(fill))
            .overlay(shape.strokeBorder(Color.regularLine, lineWidth: .borderWidthHairline))
    }

    func regularChromeBackground() -> some View {
        background(Color.regularChrome.ignoresSafeArea())
    }

    func regularGroupedRows() -> some View {
        background(
            RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous)
                .fill(Color.regularRow)
        )
    }
}

#Preview("Card on chrome") {
    HStack(spacing: .space12) {
        Text(verbatim: SampleName.documents)
            .type(.headline3)
            .frame(width: 320, height: 200, alignment: .topLeading)
            .padding(.space32)
            .regularCard()
        VStack(alignment: .leading) {
            Text(verbatim: "Budget 2026.xlsx").type(.body2(.regular))
            Text(verbatim: "90 KB").type(.body3(.regular), style: .secondary)
        }
        .padding(.space16)
        .regularGroupedRows()
    }
    .padding(.space24)
    .regularChromeBackground()
}
