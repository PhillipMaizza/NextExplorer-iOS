import ComposableArchitecture
import CoreModels
import DesignSystem
import NetworkClient
import SampleData
import SwiftUI
#if os(iOS)
    import UIKit
#endif

private enum Constants {
    static let glyphInsetFraction: CGFloat = 0.2
}

/// The server's logo as a circle: the branding image once it loads, `IconKit.serverRack`
/// until then / on failure / when no custom logo is set. Fetches `branding.appLogoUrl` with a
/// plain `URLSession` request: one small image, refetched when the URL changes.
public struct ServerLogoThumbnail: View {
    public init(branding: Branding, serverURL: URL, size: CGFloat, overrideImageData: Data? = nil) {
        self.branding = branding
        self.serverURL = serverURL
        self.size = size
        self.overrideImageData = overrideImageData
    }

    let branding: Branding
    let serverURL: URL
    var size: CGFloat
    /// A picked but unsaved logo, shown in place of the fetched one.
    var overrideImageData: Data?

    @State private var fetched: PlatformImage?
    @State private var overrideImage: PlatformImage?
    @Environment(\.displayScale) private var displayScale
    @Dependency(\.thumbnailLoader) private var thumbnailLoader

    private var maxPixelDimension: CGFloat {
        size * displayScale
    }

    public var body: some View {
        content
            .frame(width: size, height: size)
            .background(Circle().fill(Color.backgroundPrimary))
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(Color.borderPrimary, lineWidth: .borderWidthHairline))
            .task(id: branding.appLogoUrl) { await fetch() }
            .task(id: overrideImageData) { await decodeOverride() }
    }

    @ViewBuilder
    private var content: some View {
        if let overrideImage {
            Image(platformImage: overrideImage).resizable().scaledToFill()
        } else if let fetched {
            Image(platformImage: fetched).resizable().scaledToFill()
        } else {
            IconKit.serverRack
                .resizable().scaledToFit()
                .foregroundStyle(Color.secondaryDS)
                .padding(size * Constants.glyphInsetFraction)
        }
    }

    private func decodeOverride() async {
        guard let overrideImageData else {
            overrideImage = nil
            return
        }
        let image = await thumbnailLoader.decoded(overrideImageData, maxPixelDimension)
        if !Task.isCancelled {
            overrideImage = image
        }
    }

    private func fetch() async {
        guard let url = branding.resolvedLogoURL(serverURL: serverURL) else {
            fetched = nil
            return
        }
        guard let data = await thumbnailLoader.serverLogo(url) else { return }
        let image = await thumbnailLoader.decoded(data, maxPixelDimension)
        if !Task.isCancelled {
            fetched = image
        }
    }
}

#Preview {
    ServerLogoThumbnail(
        branding: Branding(appName: Branding.defaultAppName, appLogoUrl: Branding.defaultLogoPath),
        serverURL: SampleServer.url,
        size: .size48
    )
}
