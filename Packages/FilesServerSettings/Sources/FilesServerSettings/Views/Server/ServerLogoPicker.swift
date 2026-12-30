import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

private enum Metrics {
    static let logoSize: CGFloat = .size96
    static let badgeSize: CGFloat = .size32
    static let badgeIcon: CGFloat = .size12
    static let badgeBorder: CGFloat = .borderWidthFocused
}

struct ServerLogoPicker: View {
    static let edgeOverlap = Metrics.logoSize / 2

    let branding: Branding
    let serverURL: URL
    let pendingLogoData: Data?
    let onCamera: () -> Void
    let onGallery: () -> Void
    var onFile: (() -> Void)?

    var body: some View {
        Menu {
            #if os(iOS)
                Button(action: onCamera) {
                    Label { Text(L10n.ServerDetails.takePhoto) } icon: { IconKit.camera }
                }
            #endif
            Button(action: onGallery) {
                Label { Text(L10n.ServerDetails.chooseFromGallery) } icon: { IconKit.photoLibrary }
            }
            if let onFile {
                Button(action: onFile) {
                    Label { Text(L10n.ClientCertificate.chooseFile) } icon: { IconKit.folder }
                }
            }
        } label: {
            ServerLogoThumbnail(
                branding: branding,
                serverURL: serverURL,
                size: Metrics.logoSize,
                overrideImageData: pendingLogoData
            )
            .overlay(alignment: .bottomTrailing) { badge }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L10n.ServerDetails.changeLogo)
    }

    private var badge: some View {
        IconKit.cameraFill
            .resizable().scaledToFit()
            .frame(width: Metrics.badgeIcon, height: Metrics.badgeIcon)
            .foregroundStyle(Color.onAccent)
            .frame(width: Metrics.badgeSize, height: Metrics.badgeSize)
            .background(Circle().fill(Color.accent))
            .overlay(Circle().strokeBorder(Color.backgroundSecondary, lineWidth: Metrics.badgeBorder))
    }
}

extension View {
    func serverLogoOnEdge(@ViewBuilder _ logo: () -> some View) -> some View {
        overlay(alignment: .top) {
            logo().alignmentGuide(.top) { $0[VerticalAlignment.center] }
        }
    }
}

#Preview("Logo picker") {
    ServerLogoPicker(
        branding: Branding(appName: "Imladris", appLogoUrl: Branding.defaultLogoPath),
        serverURL: ServerSettingsPreview.serverURL,
        pendingLogoData: nil,
        onCamera: {},
        onGallery: {},
        onFile: {}
    )
    .padding(.space24)
}
