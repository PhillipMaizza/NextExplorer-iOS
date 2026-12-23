import DesignSystem
import SwiftUI

private enum Metrics {
    static let size: CGFloat = 200
    static let padding: CGFloat = .space12
    static let cornerRadius: CGFloat = .radiusCard
}

struct QRCodeView: View {
    let png: Data?
    let accessibilityLabel: String
    var size: CGFloat = Metrics.size

    var body: some View {
        Group {
            if let image = png.flatMap(PlatformImage.init(data:)) {
                Image(platformImage: image)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
            } else {
                DSSpinner()
            }
        }
        .frame(width: size, height: size)
        .padding(Metrics.padding)
        .background(RoundedRectangle(cornerRadius: Metrics.cornerRadius).fill(Color.white))
        .accessibilityLabel(accessibilityLabel)
    }
}

#Preview("Waiting for the picture") {
    QRCodeView(png: nil, accessibilityLabel: "QR code")
}
