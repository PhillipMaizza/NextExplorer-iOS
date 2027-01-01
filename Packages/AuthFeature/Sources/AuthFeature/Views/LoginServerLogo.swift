import CoreModels
import DesignSystem
import SwiftUI

struct LoginServerLogo: View {
    let branding: Branding?
    let logoImageData: Data?
    let size: CGFloat
    var radius: CGFloat = .radiusMedium
    var monogramType: Typography.TextType = .headline3

    @State private var logo: PlatformImage?

    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(Color.regularCard)
            .overlay {
                if let logo {
                    Image(platformImage: logo).resizable().scaledToFill()
                } else if let branding {
                    Text(String(branding.appName.prefix(1)).uppercased())
                        .type(monogramType)
                        .foregroundStyle(Color.secondaryText)
                } else {
                    IconKit.logo
                        .resizable()
                        .scaledToFit()
                        .padding(.space8)
                }
            }
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Color.primaryDS.opacity(.opacityFaint), lineWidth: .borderWidthHairline)
            )
            .accessibilityHidden(true)
            .onChange(of: logoImageData, initial: true) { _, data in
                logo = data.flatMap { PlatformImage(data: $0) }
            }
    }
}

#Preview("Logos") {
    HStack(spacing: .space16) {
        LoginServerLogo(branding: Branding(appName: "Family Cloud"), logoImageData: nil, size: .size56)
        LoginServerLogo(branding: nil, logoImageData: nil, size: .size56)
        LoginServerLogo(branding: nil, logoImageData: nil, size: .size40, radius: .radiusSmall)
    }
    .padding(.space24)
    .background(Color.regularRow)
}
