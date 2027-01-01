import DesignSystem
import FilesSettings
import Localization
import NXTSwiftUI
import PhotosUI
import SwiftUI
#if os(iOS)
    import UIKit
#endif

private enum Constants {
    static let maxPhotoUploads = 20
}

public typealias UploadPicker = UploadReviewFeature.Picker

public struct UploadPickers: ViewModifier {
    @Binding var picker: UploadPicker?
    @Binding var photosSelection: [PhotosPickerItem]
    let onDocumentsPicked: ([URL]) -> Void
    let onPhotosPicked: ([PhotosPickerItem]) -> Void
    let onCameraCaptured: (URL) -> Void

    public init(
        picker: Binding<UploadPicker?>,
        photosSelection: Binding<[PhotosPickerItem]>,
        onDocumentsPicked: @escaping ([URL]) -> Void,
        onPhotosPicked: @escaping ([PhotosPickerItem]) -> Void,
        onCameraCaptured: @escaping (URL) -> Void
    ) {
        _picker = picker
        _photosSelection = photosSelection
        self.onDocumentsPicked = onDocumentsPicked
        self.onPhotosPicked = onPhotosPicked
        self.onCameraCaptured = onCameraCaptured
    }

    private var cameraDeniedSheet: DSAlertSheet {
        DSAlertSheet(
            icon: .camera,
            title: L10n.Uploads.cameraDeniedTitle,
            message: L10n.Uploads.cameraDeniedMessage,
            confirmTitle: L10n.Common.openSettings,
            onConfirm: {
                picker = nil
                #if os(iOS)
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                #endif
            },
            onDismiss: { picker = nil }
        )
    }

    public func body(content: Content) -> some View {
        content
            .dsAlert(isPresented: $picker.isPresenting(.cameraDenied)) { cameraDeniedSheet }
            .fileImporter(
                isPresented: $picker.isPresenting(.files),
                allowedContentTypes: [.item],
                allowsMultipleSelection: true
            ) { result in
                if case let .success(urls) = result {
                    onDocumentsPicked(urls)
                }
            }
            .photosPicker(
                isPresented: $picker.isPresenting(.photos),
                selection: $photosSelection,
                maxSelectionCount: Constants.maxPhotoUploads,
                matching: .any(of: [.images, .videos])
            )
            .onChange(of: photosSelection) { _, items in
                guard !items.isEmpty else { return }
                onPhotosPicked(items)
            }
        #if os(iOS)
            .fullScreenCover(isPresented: $picker.isPresenting(.camera)) {
                CameraPicker { url in
                    picker = nil
                    if let url {
                        onCameraCaptured(url)
                    }
                }
                .ignoresSafeArea()
            }
        #endif
    }
}

/// Take Photo or Video / Upload from Gallery / Upload from Files: the shared menu behind both
/// the browse `+` and the review sheet's "Add more files" row.
public struct UploadSourceMenu<MenuLabel: View, LeadingActions: View>: View {
    private let label: () -> MenuLabel
    /// Extra items above the upload sources: the browse `+` slots "Create Folder" here; the
    /// review sheet's "Add more" leaves it empty.
    private let leadingActions: () -> LeadingActions
    /// `false` in a folder that allows creating files or folders but not uploading: the menu
    /// then offers only the leading actions.
    private let shouldIncludeUploadSources: Bool
    @Binding private var picker: UploadPicker?

    public init(
        @ViewBuilder label: @escaping () -> MenuLabel,
        @ViewBuilder leadingActions: @escaping () -> LeadingActions,
        shouldIncludeUploadSources: Bool = true,
        picker: Binding<UploadPicker?>
    ) {
        self.label = label
        self.leadingActions = leadingActions
        self.shouldIncludeUploadSources = shouldIncludeUploadSources
        _picker = picker
    }

    public var body: some View {
        #if os(macOS)
            // The Mac uploads from Finder only (a drop, or this file picker), so there is no
            // menu to choose a source from; the leading actions are an iOS toolbar concern.
            Button { picker = .files } label: {
                label()
            }
            .buttonStyle(.plain)
        #else
            menu
        #endif
    }

    private var menu: some View {
        // `.menuOrder(.fixed)`: keep Take Photo first even from the review sheet's "Add more"
        // button, where the menu opens upward and the default order would flip.
        Menu {
            leadingActions()
            if shouldIncludeUploadSources {
                uploadSources
            }
        } label: {
            label()
        }
        .menuOrder(.fixed)
        // Menu glyphs follow the tint: primary like the system's own menus, not the accent.
        .tint(Color.primaryDS)
    }

    @ViewBuilder
    private var uploadSources: some View {
        #if os(iOS)
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                Button {
                    picker = .cameraRequested
                } label: {
                    Label { Text(L10n.Uploads.actionTakePhoto) } icon: { IconKit.camera }
                }
            }
        #endif
        Button {
            picker = .photos
        } label: {
            Label { Text(L10n.Uploads.actionUploadFromPhotos) } icon: { IconKit.photo }
        }
        Button {
            picker = .files
        } label: {
            Label { Text(L10n.Uploads.actionUploadFromFiles) } icon: { IconKit.folder }
        }
    }
}

private enum DashedLabelConstants {
    static let dash: CGFloat = 4
    static let borderWidth: CGFloat = 1
    static let iconTextSpacing: CGFloat = .space4
    static let verticalPadding: CGFloat = .space12
}

/// Dashed outline "add / upload" label: a leading `+`, secondary text, a dashed
/// `.radiusControl` border. Shared by the review sheet's "Add more files" row and the empty
/// folder's upload call to action so the two read as the same control.
struct UploadDashedLabel: View {
    let title: String

    var body: some View {
        HStack(spacing: DashedLabelConstants.iconTextSpacing) {
            IconKit.plus
                .resizable().scaledToFit()
                .frame(width: .iconSmall, height: .iconSmall)
            Text(title).type(.body2(.regular), style: .secondary)
        }
        .foregroundStyle(Color.secondaryDS)
        .frame(maxWidth: .infinity)
        .padding(.vertical, DashedLabelConstants.verticalPadding)
        .overlay(
            RoundedRectangle(cornerRadius: .radiusControl)
                .stroke(
                    Color.secondaryDS,
                    style: StrokeStyle(lineWidth: DashedLabelConstants.borderWidth, dash: [DashedLabelConstants.dash])
                )
        )
        .contentShape(Rectangle())
    }
}

public extension UploadSourceMenu where LeadingActions == EmptyView {
    init(
        @ViewBuilder label: @escaping () -> MenuLabel,
        picker: Binding<UploadPicker?>
    ) {
        self.init(
            label: label,
            leadingActions: { EmptyView() },
            picker: picker
        )
    }
}
