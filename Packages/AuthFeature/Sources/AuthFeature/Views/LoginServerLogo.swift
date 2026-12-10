import ComposableArchitecture
import CoreModels
import DesignSystem
import NetworkClient
import SwiftUI

struct LoginServerLogo: View {
    let branding: Branding?
    let serverURL: URL?
    let size: CGFloat
    var radius: CGFloat = .radiusMedium
    var monogramType: Typography.TextType = .headline3

    @State private var logo: PlatformImage?
    @Dependency(\.networkClient) private var networkClient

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
            .task(id: branding?.appLogoUrl) { await fetchLogo() }
    }

    private func fetchLogo() async {
        logo = nil
        guard
            let serverURL,
            let url = branding?.resolvedLogoURL(serverURL: serverURL),
            let (data, response) = try? await networkClient.send(URLRequest(url: url)),
            HTTPStatus.success ~= response.statusCode,
            let image = PlatformImage(data: data)
        else { return }
        logo = image
    }
}

#Preview("Logos") {
    HStack(spacing: .space16) {
        LoginServerLogo(branding: Branding(appName: "Family Cloud"), serverURL: nil, size: .size56)
        LoginServerLogo(branding: nil, serverURL: nil, size: .size56)
        LoginServerLogo(branding: nil, serverURL: nil, size: .size40, radius: .radiusSmall)
    }
    .padding(.space24)
    .background(Color.regularRow)
}
