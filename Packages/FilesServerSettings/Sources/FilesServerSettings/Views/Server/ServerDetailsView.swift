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
    static let logoSize: CGFloat = .size96
    static let logoBadgeSize: CGFloat = .size32
    static let logoBadgeIcon: CGFloat = .size12
    static let logoBadgeBorder: CGFloat = .borderWidthFocused
}

/// Admin only editor for the server's app name and logo, pushed from the Settings Branding row.
/// Mirrors the web client's `SettingsBranding.vue`. The server address is fixed and read only.
public struct ServerDetailsView: View {
    @Bindable var store: StoreOf<ServerDetailsFeature>

    public init(store: StoreOf<ServerDetailsFeature>) {
        self.store = store
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.contentSpacing) {
                detailsCard
                if let errorMessage = store.errorMessage {
                    DSNote(errorMessage, kind: .error, title: L10n.Common.saveFailedTitle)
                }
            }
            .padding(.horizontal, Metrics.horizontalPadding)
            .padding(.top, Metrics.logoSize / 2 + Metrics.contentSpacing)
            .padding(.bottom, Metrics.contentSpacing)
            .animation(DSMotion.stateFade, value: store.errorMessage)
        }
        .backgroundGradient(bottomEdge: .faded)
        .settingsSaveBar(SettingsSaveBar(
            saveTitle: L10n.ServerDetails.updateButton,
            isSaving: store.isSaving,
            isSaveEnabled: store.isSaveEnabled,
            isDirty: store.isDirty,
            onSave: { store.send(.updateButtonTapped) },
            onDiscard: { store.send(.discardButtonTapped) }
        ))
        .navigationTitle(L10n.Settings.rowBranding)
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
            .photosPicker(isPresented: isShowing(.gallery), selection: $store.galleryItem, matching: .images)
            .dsAlert(isPresented: isShowing(.cameraDenied)) {
                DSAlertSheet(
                    icon: .camera,
                    title: L10n.ServerDetails.cameraDeniedTitle,
                    message: L10n.ServerDetails.cameraDeniedMessage,
                    confirmTitle: L10n.Common.openSettings,
                    dismissTitle: L10n.Dialog.notNow,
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
            Text(store.serverURL.serverHost)
                .type(.body2(.regular), style: .secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .leftToRightText()
                .textSelection(.enabled)
                .accessibilityLabel(L10n.Common.pair(L10n.ServerDetails.urlLabel, store.serverURL.serverHost))
                .frame(maxWidth: .infinity)
                .padding(.top, Metrics.logoSize / 2)
                .padding(.bottom, .space12)
            LabeledField(L10n.ServerDetails.nameLabel, help: L10n.ServerDetails.nameHelp) {
                DSTextField(
                    L10n.ServerDetails.nameLabel,
                    text: $store.nameDraft.sending(\.nameChanged),
                    prompt: Text(L10n.ServerDetails.namePlaceholder),
                    error: store.nameError
                )
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .onSubmit { store.send(.updateButtonTapped) }
            }
        }
        .overlay(alignment: .top) {
            logoPicker
                .alignmentGuide(.top) { dimension in dimension[VerticalAlignment.center] }
        }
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
            .foregroundStyle(Color.onAccent)
            .frame(width: Metrics.logoBadgeSize, height: Metrics.logoBadgeSize)
            .background(Circle().fill(Color.accent))
            .overlay(Circle().strokeBorder(Color.backgroundSecondary, lineWidth: Metrics.logoBadgeBorder))
    }

    // MARK: Pickers

    private func isShowing(_ shown: ServerDetailsFeature.Picker) -> Binding<Bool> {
        .shown(store.picker == shown, onDismiss: { store.send(.pickerDismissed(shown)) })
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

#Preview("Default logo") {
    NavigationStack { ServerDetailsView(store: previewStore()) }
}

#Preview("Photo picked: dirty") {
    NavigationStack {
        ServerDetailsView(store: previewStore {
            $0.nameDraft = SampleName.rivendellCloud
            $0.pendingLogoData = previewLogoData
        })
    }
}

#Preview("Saving") {
    NavigationStack {
        ServerDetailsView(store: previewStore {
            $0.nameDraft = "Imladris"
            $0.isSaving = true
        })
    }
}

#Preview("Save error") {
    NavigationStack {
        ServerDetailsView(store: previewStore {
            $0.nameDraft = "Imladris"
            $0.errorMessage = "Couldn't reach the server. Check your connection and try again."
        })
    }
}

#Preview("Empty name") {
    NavigationStack {
        ServerDetailsView(store: previewStore { $0.nameDraft = "" })
    }
}
