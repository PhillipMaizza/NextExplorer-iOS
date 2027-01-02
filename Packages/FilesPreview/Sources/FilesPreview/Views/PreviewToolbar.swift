import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesMediaPlayer
import FilesSettings
import FilesSupport
import Localization
import SwiftUI

#if os(iOS)
    private enum TitleMetrics {
        static let buttonRoom: CGFloat = .size44 + .space12
        static let edgeRoom: CGFloat = .space40
    }
#endif

/// The chrome every full screen media preview shares: an inline title whose menu holds the file
/// actions, a top leading close, and a bottom bar with system share and delete (or those two in
/// the title menu too, `hasBottomBar: false`). These are
/// plain `.toolbar` items inside the caller's `NavigationStack`, so the OS gives them Liquid
/// Glass, correct sizing/spacing, safe area insets and accessibility for free: the preview
/// only supplies the actions.
extension View {
    func previewChrome(
        title: String? = nil,
        subtitle: String? = nil,
        systemShare: SystemShareSource = .unavailable,
        onShareLink: (() -> Void)? = nil,
        onRename: (() -> Void)? = nil,
        onDownload: (() -> Void)? = nil,
        onDelete: (() -> Void)? = nil,
        onInfo: (() -> Void)? = nil,
        onMove: (() -> Void)? = nil,
        onCopy: (() -> Void)? = nil,
        offline: PreviewOfflineAction? = nil,
        onEdit: (() -> Void)? = nil,
        hasFrostedBars: Bool = false,
        hasBottomBar: Bool = true,
        file: FileItem? = nil,
        hasOpenWithPage: Bool = false,
        playbackSpeed: Binding<PlaybackSpeed>? = nil,
        onClose: @escaping () -> Void
    ) -> some View {
        modifier(PreviewChrome(
            offline: offline,
            onEdit: onEdit,
            hasFrostedBars: hasFrostedBars,
            hasBottomBar: hasBottomBar,
            file: file,
            hasOpenWithPage: hasOpenWithPage,
            playbackSpeed: playbackSpeed,
            title: title,
            subtitle: subtitle,
            systemShare: systemShare,
            onShareLink: onShareLink,
            onRename: onRename,
            onDownload: onDownload,
            onDelete: onDelete,
            onInfo: onInfo,
            onMove: onMove,
            onCopy: onCopy,
            onClose: onClose
        ))
    }
}

private struct PreviewChrome: ViewModifier {
    /// Set by a caller that knows the current file (the gallery); otherwise the environment's.
    let offline: PreviewOfflineAction?
    /// Opens the file on screen in the text editor; `nil` hides the button.
    let onEdit: (() -> Void)?
    /// Frosted bars that the page scrolls under; otherwise clear.
    let hasFrostedBars: Bool
    /// Share and Delete along the bottom; without it they join the title's menu, leaving the
    /// bottom of the page to the content (a video's own controls, the gallery's pages).
    let hasBottomBar: Bool
    /// The file on screen, which names the save action: a photo or video goes to Photos.
    let file: FileItem?
    let hasOpenWithPage: Bool
    let playbackSpeed: Binding<PlaybackSpeed>?
    @Environment(\.previewOffline) private var environmentOffline
    @Environment(\.canExportPreview) private var canExport
    let title: String?
    let subtitle: String?
    let systemShare: SystemShareSource
    let onShareLink: (() -> Void)?
    let onRename: (() -> Void)?
    let onDownload: (() -> Void)?
    let onDelete: (() -> Void)?
    /// Get Info, Move and Copy, like the list's long press menu; `nil` leaves one out.
    let onInfo: (() -> Void)?
    let onMove: (() -> Void)?
    let onCopy: (() -> Void)?
    let onClose: () -> Void
    /// Share started from the title menu, whose item is gone the moment it is tapped.
    @State private var shareModel = SystemShareModel()
    #if os(iOS)
        @Environment(\.screen) private var screen
        @State private var pageWidth: CGFloat = .zero
        @State private var finder: TextFinder?
    #endif

    private var offlineAction: PreviewOfflineAction? {
        offline ?? environmentOffline
    }

    private var downloadTitle: String {
        #if os(macOS)
            L10n.PreviewToolbar.download
        #else
            if let file, file.isImage || file.isRawImage {
                L10n.PreviewToolbar.savePhoto
            } else if let file, file.isVideo {
                L10n.PreviewToolbar.saveVideo
            } else {
                L10n.Browse.actionDownload
            }
        #endif
    }

    /// A title menu glyph in the primary color, not the accent.
    private func menuIcon(_ image: Image) -> some View {
        image.foregroundStyle(Color.primaryDS)
    }

    private var shareSource: SystemShareSource {
        canExport ? systemShare : .unavailable
    }

    private var hasSystemShare: Bool {
        if case .unavailable = shareSource {
            return false
        }
        return true
    }

    func body(content: Content) -> some View {
        #if os(macOS)
            // A sheet on the Mac shows no NavigationStack toolbar, so the chrome is a bar of its
            // own across the top, like Preview's title bar.
            content
                .safeAreaInset(edge: .top, spacing: 0) { macBar }
                .environment(\.macPreviewDownload, onDownload.map(MacPreviewDownload.init))
        #else
            content
                .onGeometryChange(for: CGFloat.self, of: \.size.width) { pageWidth = $0 }
                .onTextFinderChange($finder)
                .navigationTitle(title ?? "")
                .navigationBarTitleDisplayMode(.inline)
                .modifier(PreviewSubtitle(text: screen.usesPadDesign ? subtitle : nil))
                .toolbarBackground(
                    file?.isPreviewedOnAppBackground == true
                        ? AnyShapeStyle(Color.backgroundPrimary)
                        : AnyShapeStyle(.bar),
                    for: .navigationBar,
                    .bottomBar
                )
                .toolbarBackgroundVisibility(hasFrostedBars ? .visible : .hidden, for: .navigationBar)
                .toolbarBackgroundVisibility(hasFrostedBars ? .visible : .automatic, for: .bottomBar)
                .tint(Color.primaryDS)
                .toolbar { navigationToolbar }
                .systemShareSheet(shareModel)
                .systemShareFailureToast(shareModel)
                .modifier(PreviewPrint(
                    source: screen.usesPadDesign ? shareSource : .unavailable,
                    fileName: file?.name
                ))
                .onDisappear { shareModel.cancel() }
                .onChange(of: shareSource.fileID) { shareModel.cancel() }
        #endif
    }

    #if os(iOS)
        private var titleWidth: CGFloat {
            let buttons = [true, onEdit != nil, finder != nil, playbackSpeed != nil, shareModel.isPreparing]
                .count(where: \.self)
            return max(pageWidth - CGFloat(buttons) * TitleMetrics.buttonRoom - TitleMetrics.edgeRoom, .zero)
        }

        @ToolbarContentBuilder
        private var navigationToolbar: some ToolbarContent {
            if !screen.usesPadDesign {
                ToolbarItem(placement: .principal) {
                    Menu {
                        fileActions(hasBottomBar ? PreviewMenuActions.all.subtracting([.share, .delete]) : .all)
                    } label: {
                        PhoneTitle(title: title ?? "", subtitle: subtitle)
                            .frame(maxWidth: titleWidth)
                    }
                    .tint(Color.primaryDS)
                }
            }
            if let onEdit {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { onEdit() } label: { IconKit.rename.foregroundStyle(Color.primaryDS) }
                        .accessibilityLabelWithTooltip(L10n.Common.edit)
                }
            }
            FindToolbarItem(finder: finder)
            if let playbackSpeed {
                ToolbarItem(placement: .topBarTrailing) {
                    PlaybackSpeedMenu(speed: playbackSpeed)
                        .tint(Color.primaryDS)
                }
            }
            if shareModel.isPreparing {
                ToolbarItem(placement: .topBarTrailing) {
                    DSSpinner()
                        .accessibilityLabel(L10n.Common.loading)
                }
            }
            if screen.usesPadDesign {
                padActions
            }
            DismissToolbarItem(L10n.PreviewToolbar.close, action: onClose)
            if hasBottomBar, !screen.usesPadDesign {
                ToolbarItemGroup(placement: .bottomBar) {
                    SystemShareButton(source: shareSource)
                    if let onDelete {
                        Spacer()
                        Button { onDelete() } label: { IconKit.delete.foregroundStyle(Color.negative) }
                            .accessibilityLabelWithTooltip(L10n.PreviewToolbar.delete)
                    }
                }
            }
        }

        private var padActions: some ToolbarContent {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if hasSystemShare {
                    SystemShareButton(source: shareSource)
                }
                if let onDownload {
                    Button { onDownload() } label: { IconKit.download.foregroundStyle(Color.primaryDS) }
                        .accessibilityLabelWithTooltip(downloadTitle)
                }
                if let onInfo {
                    Button { onInfo() } label: { IconKit.info.foregroundStyle(Color.primaryDS) }
                        .accessibilityLabelWithTooltip(L10n.Browse.actionGetInfo)
                }
                if [onShareLink, onRename, onMove, onCopy, onDelete].contains(where: { $0 != nil })
                    || offlineAction != nil
                {
                    Menu {
                        fileActions([.shareLink, .delete])
                    } label: {
                        IconKit.ellipsis.foregroundStyle(Color.primaryDS)
                    }
                    .accessibilityLabelWithTooltip(L10n.Common.more)
                }
            }
        }
    #endif

    #if os(macOS)
        private var hasMenuOnlyActions: Bool {
            [onInfo, onRename, onMove, onCopy, onDownload, onDelete].contains { $0 != nil } || offlineAction != nil
        }
    #endif

    /// The file's actions, grouped: about the file, sending it, keeping it, removing it. The
    /// title menu on iOS, the More menu on the Mac.
    private func offlineButton(_ action: PreviewOfflineAction) -> some View {
        RemovableMenuButton(
            title: OfflineBulkAction(isKept: action.isOn).title,
            icon: IconKit.availableOffline,
            isRemoval: action.isOn,
            action: action.toggle
        )
    }

    @ViewBuilder
    private func fileActions(_ included: PreviewMenuActions) -> some View {
        Section {
            menuButton(L10n.Browse.actionGetInfo, icon: IconKit.info, action: included.contains(.info) ? onInfo : nil)
            menuButton(L10n.PreviewToolbar.rename, icon: IconKit.rename, action: onRename)
            menuButton(MoveActionStyle.title, icon: IconKit.move, action: onMove)
            menuButton(L10n.Browse.actionCopy, icon: IconKit.copy, action: onCopy)
        }
        Section {
            menuButton(
                L10n.PreviewToolbar.createShareLink,
                icon: IconKit.link,
                action: included.contains(.shareLink) ? onShareLink : nil
            )
            if included.contains(.share), hasSystemShare {
                Button { shareModel.prepare(shareSource) } label: {
                    Label { Text(L10n.PreviewToolbar.share) } icon: { menuIcon(IconKit.share) }
                }
                .disabled(shareModel.isPreparing)
            }
            menuButton(downloadTitle, icon: IconKit.download, action: included.contains(.download) ? onDownload : nil)
        }
        if let offlineAction {
            Section { offlineButton(offlineAction) }
        }
        if included.contains(.delete), let onDelete {
            Section {
                RemovableMenuButton(title: L10n.PreviewToolbar.delete, icon: IconKit.delete, isRemoval: true) {
                    onDelete()
                }
            }
        }
    }

    /// One plain menu entry in the primary color; `nil` leaves it out.
    @ViewBuilder
    private func menuButton(_ title: String, icon: Image, action: (() -> Void)?) -> some View {
        if let action {
            Button { action() } label: {
                Label { Text(title) } icon: { menuIcon(icon) }
            }
        }
    }

    #if os(macOS)
        private var macBar: some View {
            MacPreviewBar(title: title, file: file, subtitle: subtitle, onClose: onClose) {
                if let playbackSpeed {
                    PlaybackSpeedMenu(speed: playbackSpeed) { speed in
                        if speed == .normal {
                            IconGlyph(IconKit.speed)
                        } else {
                            PlaybackSpeedGlyph(speed: speed)
                                .foregroundStyle(Color.primaryDS)
                                .padding(.horizontal, .space8)
                                .regularHeight(points: ControlHeight.large.points)
                                .background(Capsule().fill(Color.regularButtonRaised).elevation(.level1))
                        }
                    }
                    .fixedSize()
                }
                if let onEdit {
                    DSIconButton(IconKit.rename, label: L10n.Common.edit, action: onEdit)
                }
                if hasSystemShare {
                    if file?.isUnsupportedForPreview != true, !hasOpenWithPage {
                        MacOpenWithMenu(source: shareSource)
                    }
                    SystemShareButton(source: shareSource)
                }
                if let onShareLink {
                    DSIconButton(IconKit.link, label: L10n.PreviewToolbar.createShareLink, action: onShareLink)
                }
                if hasMenuOnlyActions {
                    Menu {
                        fileActions([.info, .download, .delete])
                    } label: {
                        IconGlyph(IconKit.ellipsis)
                    }
                    .menuStyle(.button)
                    .buttonStyle(.plain)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .accessibilityLabelWithTooltip(L10n.Common.more)
                }
            }
        }
    #endif
}

#if os(iOS)
    private struct PhoneTitle: View {
        let title: String
        let subtitle: String?

        var body: some View {
            HStack(spacing: .space4) {
                VStack(spacing: .zero) {
                    Text(title)
                        .type(.body2(.semibold), style: .primaryOnSurface)
                        .truncationMode(.middle)
                    if let subtitle {
                        Text(subtitle).type(.caption(.regular), style: .secondary)
                    }
                }
                .lineLimit(1)
                IconKit.chevronDown
                    .resizable()
                    .scaledToFit()
                    .frame(width: .size12, height: .size12)
                    .foregroundStyle(Color.secondaryDS)
                    .accessibilityHidden(true)
            }
        }
    }

    private struct PreviewSubtitle: ViewModifier {
        let text: String?

        func body(content: Content) -> some View {
            if #available(iOS 26.0, *), let text {
                content.navigationSubtitle(text)
            } else {
                content
            }
        }
    }
#endif
