import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import NXTSwiftUI
import PhotosUI
import SwiftUI
#if os(macOS)
    import NXTAppKit
#endif
#if os(iOS)
    import UIKit
#endif

private enum Metrics {
    static let contentSpacing: CGFloat = .space16
    static let horizontalPadding: CGFloat = .space16
    static let sectionSpacing: CGFloat = .space32
    static let fieldSpacing: CGFloat = .space4
    static let logoSize: CGFloat = .size96
    static let logoBadgeSize: CGFloat = .size32
    static let logoBadgeIcon: CGFloat = .iconXSmall
    static let logoBadgeBorder: CGFloat = 2
    static let disabledFieldOpacity: Double = 0.55
}

/// Admin only editor for the server's app name and logo, pushed from the Settings server row.
/// Mirrors the web client's `SettingsBranding.vue`. The server address is fixed and read only.
public struct ServerDetailsView: View {
    @Bindable var store: StoreOf<ServerDetailsFeature>
    let availability: ServerAvailability

    public init(store: StoreOf<ServerDetailsFeature>, availability: ServerAvailability) {
        self.store = store
        self.availability = availability
    }

    @State private var gallerySelection: PhotosPickerItem?

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.contentSpacing) {
                detailsCard

                if let error = store.errorMessage {
                    DSNote(error, kind: .error)
                }

                ServerAvailabilityCard(availability: availability)

                DSButton(L10n.ServerDetails.updateButton, style: .primary, isLoading: store.isSaving) {
                    store.send(.updateButtonTapped)
                }
                .disabled(!store.isSaveEnabled)
                .padding(.top, .space4)
                .formActionAlignment()
            }
            .padding(.horizontal, Metrics.horizontalPadding)
            .padding(.top, Metrics.logoSize / 2 + Metrics.contentSpacing)
            .padding(.bottom, Metrics.contentSpacing)
        }
        .backgroundGradient()
        .navigationTitle(L10n.ServerDetails.navigationTitle)
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        #if os(iOS)
            .fullScreenCover(isPresented: isShowing(.camera)) {
                PhotoCapturePicker { image in
                    store.send(.pickerClosed)
                    if let image {
                        store.send(.logoImageChosen(PickedLogoImage(image)))
                    }
                }
                .ignoresSafeArea()
            }
        #endif
            .photosPicker(isPresented: isShowing(.gallery), selection: $gallerySelection, matching: .images)
            .onChange(of: gallerySelection) { _, item in
                guard let item else { return }
                gallerySelection = nil
                Task { await loadGalleryImage(item) }
            }
            .dsAlert(isPresented: isShowing(.cameraDenied)) {
                DSAlertSheet(
                    icon: .camera,
                    title: L10n.ServerDetails.cameraDeniedTitle,
                    message: L10n.ServerDetails.cameraDeniedMessage,
                    confirmTitle: L10n.Common.openSettings,
                    onConfirm: {
                        store.send(.pickerClosed)
                        #if os(iOS)
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        #endif
                    },
                    onDismiss: { store.send(.pickerClosed) }
                )
            }
            .onAppear { store.send(.onAppear) }
    }

    // MARK: Card

    private var detailsCard: some View {
        Card {
            VStack(spacing: Metrics.sectionSpacing) {
                section(L10n.ServerDetails.nameLabel, error: store.nameError) {
                    DSTextField(
                        L10n.ServerDetails.namePlaceholder,
                        text: $store.nameDraft.sending(\.nameChanged)
                    )
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .onSubmit { store.send(.updateButtonTapped) }
                }

                section(L10n.ServerDetails.urlLabel) {
                    DSTextField(L10n.ServerDetails.urlLabel, text: .constant(store.serverURL.absoluteString))
                        .disabled(true)
                        .opacity(Metrics.disabledFieldOpacity)
                    Text(L10n.ServerDetails.urlFootnote)
                        .type(.body3(.regular), style: .tertiary)
                }
            }
            .padding(.top, Metrics.logoSize / 2)
            .padding(.vertical, .space8)
        }
        .overlay(alignment: .top) {
            logoPicker
                .alignmentGuide(.top) { dimension in dimension[VerticalAlignment.center] }
        }
    }

    private func section(
        _ title: String,
        error: String? = nil,
        @ViewBuilder content: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: Metrics.fieldSpacing) {
            DSFieldLabel(title, uppercased: false)
            content()
            if let error {
                DSNote(error, kind: .error)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Tapping the logo opens the source menu directly: no separate button.
    private var logoPicker: some View {
        Menu {
            #if os(iOS)
                Button { store.send(.cameraButtonTapped) } label: {
                    Label { Text(L10n.ServerDetails.takePhoto) } icon: { IconKit.camera }
                }
            #endif
            Button { store.send(.galleryButtonTapped) } label: {
                Label { Text(L10n.ServerDetails.chooseFromGallery) } icon: { IconKit.photoLibrary }
            }
        } label: {
            ServerLogoThumbnail(
                branding: store.branding,
                serverURL: store.serverURL,
                size: Metrics.logoSize,
                overrideImageData: store.pendingLogoData
            )
            .overlay(alignment: .bottomTrailing) { logoBadge }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L10n.ServerDetails.changeLogo)
    }

    private var logoBadge: some View {
        IconKit.cameraFill
            .resizable().scaledToFit()
            .frame(width: Metrics.logoBadgeIcon, height: Metrics.logoBadgeIcon)
            .foregroundStyle(Color.white)
            .frame(width: Metrics.logoBadgeSize, height: Metrics.logoBadgeSize)
            .background(Circle().fill(Color.accent))
            .overlay(Circle().strokeBorder(Color.backgroundSecondary, lineWidth: Metrics.logoBadgeBorder))
    }

    // MARK: Pickers

    private func isShowing(_ shown: ServerDetailsFeature.Picker) -> Binding<Bool> {
        .shown(store.picker == shown, onDismiss: { store.send(.pickerDismissed(shown)) })
    }

    private func loadGalleryImage(_ item: PhotosPickerItem) async {
        guard let picked = try? await item.loadTransferable(type: Data.self) else {
            store.send(.logoPickFailed)
            return
        }
        guard !Task.isCancelled else { return }
        store.send(.logoBytesChosen(picked))
    }
}

// MARK: - Previews

@MainActor
private func previewStore(
    branding: Branding = Branding(appName: SampleName.rivendellCloud, appLogoUrl: Branding.defaultLogoPath),
    _ mutate: @Sendable (inout ServerDetailsFeature.State) -> Void = { _ in }
) -> StoreOf<ServerDetailsFeature> {
    var state = ServerDetailsFeature.State(
        serverURL: URL(string: "https://cloud.rivendell.example.com")!,
        branding: branding
    )
    mutate(&state)
    return Store(initialState: state) {
        ServerDetailsFeature()
    } withDependencies: {
        $0.filesClient = .previewValue
        $0.filesClient.fetchBranding = { _ in branding }
    }
}

/// A sample logo for the previews: an indigo square with a white dot in the middle.
private enum PreviewLogo {
    static let side: CGFloat = 200
    static let dotInset: CGFloat = side / 4
    static var bounds: CGRect {
        CGRect(x: 0, y: 0, width: side, height: side)
    }

    static var dot: CGRect {
        bounds.insetBy(dx: dotInset, dy: dotInset)
    }
}

private let previewLogoData: Data = {
    #if os(macOS)
        let image = PlatformImageRenderer.image(size: PreviewLogo.bounds.size, opaque: true) { context in
            context.setFillColor(NSColor.systemIndigo.cgColor)
            context.fill(PreviewLogo.bounds)
            context.setFillColor(NSColor.white.cgColor)
            context.fillEllipse(in: PreviewLogo.dot)
        }
        return image?.jpegData(compressionQuality: ServerDetailsFeature.logoJPEGQuality) ?? Data()
    #else
        let renderer = UIGraphicsImageRenderer(size: PreviewLogo.bounds.size)
        return renderer.image { ctx in
            UIColor.systemIndigo.setFill()
            ctx.fill(PreviewLogo.bounds)
            UIColor.white.setFill()
            ctx.cgContext.fillEllipse(in: PreviewLogo.dot)
        }.jpegData(compressionQuality: ServerDetailsFeature.logoJPEGQuality) ?? Data()
    #endif
}()

private let previewAvailability = ServerAvailability(
    address: "nas.local",
    version: "3.1.0",
    missing: [.trash, .fileVersions]
)

#Preview("Default logo") {
    NavigationStack { ServerDetailsView(store: previewStore(), availability: previewAvailability) }
}

#Preview("Photo picked: dirty") {
    NavigationStack {
        ServerDetailsView(store: previewStore {
            $0.nameDraft = SampleName.rivendellCloud
            $0.pendingLogoData = previewLogoData
        }, availability: previewAvailability)
    }
}

#Preview("Saving") {
    NavigationStack {
        ServerDetailsView(store: previewStore {
            $0.nameDraft = "Imladris"
            $0.isSaving = true
        }, availability: previewAvailability)
    }
}

#Preview("Save error") {
    NavigationStack {
        ServerDetailsView(store: previewStore {
            $0.nameDraft = "Imladris"
            $0.errorMessage = "Couldn't reach the server. Check your connection and try again."
        }, availability: previewAvailability)
    }
}

#Preview("Empty name") {
    NavigationStack {
        ServerDetailsView(store: previewStore { $0.nameDraft = "" }, availability: previewAvailability)
    }
}
