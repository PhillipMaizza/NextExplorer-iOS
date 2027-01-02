import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI
#if os(iOS)
    import UIKit
#endif

private enum Constants {
    static let contentSpacing: CGFloat = .space24
    static let sectionSpacing: CGFloat = .space8
    static let horizontalPadding: CGFloat = .space24
    static let verticalPadding: CGFloat = .space24
    static let copyIconSize: CGFloat = .size16
}

/// The "Create Share Link" sheet: mirrors the web client's `ShareDialog.vue`, in the app's
/// design system idiom. Two screens: the form, then (`store.createdShare != nil`) the
/// created link confirmation.
public struct CreateShareLinkSheet: View {
    @Bindable var store: StoreOf<CreateShareLinkFeature>
    /// When set, the created link state shows a "View in Shared" button that runs this
    /// (the caller dismisses the preview / switches to the Shared tab).
    var onViewShares: (() -> Void)?
    @Environment(\.dismiss) private var dismiss
    @State private var page = Page.form
    @Environment(\.isRegularLayout) private var isRegularLayout
    private typealias CopiedField = CreateShareLinkFeature.CopiedField

    public init(store: StoreOf<CreateShareLinkFeature>, onViewShares: (() -> Void)? = nil) {
        self.store = store
        self.onViewShares = onViewShares
    }

    public var body: some View {
        if isRegularLayout {
            CreateShareLinkDialog(store: store, onViewShares: onViewShares)
        } else {
            phoneBody
        }
    }

    @ViewBuilder
    private var phoneBody: some View {
        #if os(iOS)
            if store.createdShare == nil {
                VStack(spacing: 0) {
                    formHeader
                        .padding(.horizontal, Constants.horizontalPadding)
                        .padding(.vertical, Constants.verticalPadding)
                    switch page {
                    case .form:
                        CreateShareForm(store: store) { page = .people }
                            .disabled(store.isCreating)
                        footerButtons
                    case .people:
                        SharePeopleList(
                            users: Array(store.shareableUsers),
                            selectedUserIDs: store.selectedUserIDs,
                            usersPhase: store.usersPhase,
                            onRetry: { store.send(.targetChanged(.users)) },
                            onToggleUser: { store.send(.userToggled($0)) }
                        )
                    }
                }
                .animation(DSMotion.stateFade, value: page)
                .background(Color.backgroundPrimary)
                .presentationBackground(Color.backgroundPrimary)
                .presentationDetents([.large])
                .dsDiscardGuard(
                    isDirty: store.isDirty,
                    canSave: store.isCreateEnabled && !store.isPasswordMissing
                ) {
                    store.send(.createButtonTapped)
                }
                .task { store.send(.onAppear) }
            } else {
                createdSheet
            }
        #else
            createdSheet
        #endif
    }

    private enum Page {
        case form
        case people

        var title: String {
            switch self {
            case .form: L10n.CreateShare.title
            case .people: L10n.Shared.people
            }
        }
    }

    private var formHeader: some View {
        DSSheetHeader(
            icon: IconKit.link,
            title: page.title,
            closeAccessibilityLabel: L10n.Common.close,
            back: page == .people
                ? .init(accessibilityLabel: L10n.Common.back) { page = .form }
                : nil,
            onClose: { dismiss() }
        )
    }

    private var sheetHeader: some View {
        DSSheetHeader(
            icon: IconKit.link,
            title: L10n.CreateShare.createdBanner,
            closeAccessibilityLabel: L10n.Common.close,
            onClose: { dismiss() }
        )
    }

    private var createdSheet: some View {
        DSDynamicHeightSheet(maxHeightFraction: DSSheetHeight.tallFraction) {
            VStack(alignment: .leading, spacing: Constants.contentSpacing) {
                sheetHeader
                createdContent
            }
            .padding(.horizontal, Constants.horizontalPadding)
            .padding(.vertical, Constants.verticalPadding)
        } footer: {
            footerButtons
        }
        .task { store.send(.onAppear) }
    }

    private var footerButtons: some View {
        DSSheetFooter {
            if store.createdShare != nil {
                VStack(spacing: .space12) {
                    Button {
                        store.send(.copyButtonTapped(.shareLink), animation: DSMotion.quickFade)
                    } label: {
                        let isCopied = store.copied == .shareLink
                        DSButtonLabel(
                            isCopied ? L10n.Common.copied : L10n.Shared.copyLink,
                            icon: isCopied ? IconKit.copied : IconKit.copy
                        )
                    }
                    .buttonStyle(.ds(.primary, width: .full))
                    if let onViewShares {
                        Button(L10n.CreateShare.viewInShared) {
                            dismiss()
                            onViewShares()
                        }
                        .buttonStyle(.ds(.secondary, width: .full))
                    }
                }
            } else {
                VStack(spacing: .space12) {
                    if let errorMessage = store.errorMessage {
                        DSNote(errorMessage, kind: .error)
                    }
                    Button(L10n.CreateShare.submit) {
                        store.send(.createButtonTapped)
                    }
                    .buttonStyle(.ds(.primary, width: .full, isLoading: store.isCreating))
                    .disabled(!store.isCreateEnabled || store.isPasswordMissing)
                }
            }
        }
    }

    // MARK: Created

    @ViewBuilder
    private var createdContent: some View {
        if let created = store.createdShare {
            VStack(alignment: .leading, spacing: Constants.contentSpacing) {
                section(L10n.CreateShare.sectionShareLink) {
                    linkField(value: store.shareLinkText, field: .shareLink)
                }

                VStack(alignment: .leading, spacing: Constants.sectionSpacing) {
                    HStack {
                        DSFieldLabel(
                            created.share.isDirectory
                                ? L10n.CreateShare.directFolderLink
                                : L10n.CreateShare.directFileLink
                        )
                        Spacer()
                        if !created.share.isDirectory {
                            Picker(
                                L10n.CreateShare.directLinkMode,
                                selection: $store.directLinkMode.sending(\.directLinkModeChanged)
                            ) {
                                ForEach(DirectLinkMode.allCases) { mode in
                                    Text(mode.title).tag(mode)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .fixedSize()
                            .tint(Color.secondaryDS)
                        }
                    }
                    linkField(value: store.directLinkText, field: .directLink)
                }

                HStack(alignment: .top, spacing: .space12) {
                    ShareFactTile(
                        label: L10n.CreateShare.summaryExpires,
                        value: created.share.expiryDateText,
                        detail: store.expiryDetailText
                    )
                    ShareFactTile(
                        label: L10n.CreateShare.summaryAccess,
                        value: created.share.accessChoice.title,
                        detail: created.share.accessChoice.hint(isDirectory: created.share.isDirectory)
                    )
                }

                ShareRecipientList(
                    title: L10n.CreateShare.summarySharedWith,
                    audienceTitle: created.share.sharingType.audienceTitle(people: store.recipientNames),
                    audienceIcon: created.share.audienceIcon,
                    recipients: store.recipients
                )

                if created.share.hasPassword {
                    summaryRow(IconKit.lock, L10n.Common.password, L10n.CreateShare.summaryPasswordProtected)
                }
            }
        }
    }

    private func summaryRow(_ icon: Image, _ label: String, _ value: String) -> some View {
        HStack(spacing: .space8) {
            icon
                .resizable().scaledToFit()
                .foregroundStyle(Color.secondaryDS)
                .frame(width: Constants.copyIconSize, height: Constants.copyIconSize)
            Text(label).type(.body2(.regular), style: .secondary)
            Spacer()
            Text(value)
                .type(.body2(.semibold), style: .primaryOnSurface)
                .lineLimit(1)
                .truncationMode(.tail)
        }
    }

    // MARK: Shared pieces

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Constants.sectionSpacing) {
            DSFieldLabel(title)
            content()
        }
        .environment(\.hasOuterFieldLabel, true)
    }

    private func linkField(value: String, field: CopiedField) -> some View {
        CopyField(value, isCopied: store.copied == field) {
            store.send(.copyButtonTapped(field), animation: DSMotion.quickFade)
        }
    }
}

private func previewState() -> CreateShareLinkFeature.State {
    CreateShareLinkFeature.State(
        serverURL: sharedPreviewServerURL,
        itemName: "Electricity",
        itemPath: "Documents/Bills",
        isDirectory: true,
        now: .now
    )
}

#Preview("Form") {
    Color.clear.sheet(isPresented: .constant(true)) {
        CreateShareLinkSheet(
            store: Store(
                initialState: previewState()
            ) {
                CreateShareLinkFeature()
            } withDependencies: {
                $0.filesClient = .previewValue
            }
        )
    }
}

#Preview("Created") {
    Color.clear.sheet(isPresented: .constant(true)) {
        CreateShareLinkSheet(
            store: Store(
                initialState: {
                    var state = previewState()
                    state.step = .created(CreatedShare(
                        share: Share(
                            id: "s1", shareToken: "UrkLIGIHMF", ownerId: "u",
                            sourcePath: "Documents/Bills/Electricity", isDirectory: true,
                            accessMode: .readonly, sharingType: .anyone, hasPassword: false,
                            createdAt: Date(), updatedAt: Date()
                        ),
                        shareUrl: URL(string: "https://cloud.example.com/share/UrkLIGIHMF")!,
                        directFileUrl: URL(string: "https://cloud.example.com/api/share/UrkLIGIHMF/file")!
                    ))
                    return state
                }()
            ) {
                CreateShareLinkFeature()
            } withDependencies: {
                $0.filesClient = .previewValue
            }
        )
    }
}
