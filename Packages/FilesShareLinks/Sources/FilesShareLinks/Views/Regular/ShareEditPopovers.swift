import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

private enum Metrics {
    #if os(iOS)
        static let width: CGFloat = 380
        static let padding: CGFloat = .space24
    #else
        static let width: CGFloat = 350
        static let padding: CGFloat = .space16
    #endif
    static let offOpacity: Double = .opacityHalf
    static let endsDate = Date.FormatStyle.dateTime.weekday(.abbreviated).month(.abbreviated).day().year()
    #if os(iOS)
        static let buttonSize = FormSheetMetrics.buttonSize
    #else
        static let buttonSize = DSButtonSize.small
    #endif
}

private enum ExpiryShortcut: Int, CaseIterable {
    case tomorrow = 1
    case week = 7
    case month = 30
    case twoMonths = 60

    var title: String {
        switch self {
        case .tomorrow: L10n.Shared.tomorrow
        case .week: L10n.Shared.inSevenDays
        case .month: L10n.Shared.inThirtyDays
        case .twoMonths: L10n.Shared.inSixtyDays
        }
    }
}

struct ShareEditPopover<Content: View>: View {
    let store: StoreOf<EditShareFeature>
    var isSaveEnabled: Bool?
    let onSave: () -> Void
    let onCancel: () -> Void
    @ViewBuilder let content: () -> Content

    private var errorMessage: String? {
        store.fieldError?.message ?? store.errorMessage
    }

    var body: some View {
        VStack(alignment: .leading, spacing: .space16) {
            content()
            if let errorMessage {
                DSNote(errorMessage, kind: .error)
            }
            HStack(spacing: .space8) {
                Spacer()
                Button(L10n.Common.cancel, action: onCancel)
                    .buttonStyle(.ds(.secondary, size: Metrics.buttonSize))
                    .keyboardShortcut(.cancelAction)
                Button(L10n.Common.save, action: onSave)
                    .buttonStyle(.ds(.primary, size: Metrics.buttonSize))
                    .keyboardShortcut(.defaultAction)
                    .disabled(!(isSaveEnabled ?? store.isSaveEnabled))
            }
        }
        .padding(Metrics.padding)
        .frame(width: Metrics.width)
        .presentationBackground(Color.regularCard)
        .disabled(store.isSaving)
        .task { store.send(.task) }
    }
}

public struct ShareExpiryPopover: View {
    @Bindable var store: StoreOf<EditShareFeature>
    let onCancel: () -> Void

    @Environment(\.calendar) private var calendar

    private var earliestDay: Date {
        calendar.date(byAdding: .day, value: 1, to: store.openedAt) ?? store.openedAt
    }

    private var footer: String {
        guard store.isExpiryEnabled else { return L10n.EditShare.neverFooter }
        return ServerSettingsMetrics.joined([
            L10n.Shared.endsOn(store.expiresAt.formatted(Metrics.endsDate)),
            L10n.Shared.daysLeft(store.daysLeft),
        ])
    }

    public init(store: StoreOf<EditShareFeature>, onCancel: @escaping () -> Void) {
        self.store = store
        self.onCancel = onCancel
    }

    public var body: some View {
        ShareEditPopover(store: store, onSave: { store.send(.saveButtonTapped) }, onCancel: onCancel) {
            Toggle(isOn: $store.isExpiryEnabled.sending(\.expiryEnabledChanged)) {
                Text(L10n.Shared.linkExpires)
                    .type(.body2(.bold))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .toggleStyle(.regularSwitch)
            ViewThatFits(in: .horizontal) {
                shortcuts(ExpiryShortcut.allCases)
                shortcuts(ExpiryShortcut.allCases.dropLast())
            }
            MonthCalendar(selection: $store.expiresAt.sending(\.expiresAtChanged), minimum: earliestDay)
                .opacity(store.isExpiryEnabled ? 1 : Metrics.offOpacity)
            Text(footer)
                .type(.body3(.regular), style: .secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func shortcuts(_ shown: some RandomAccessCollection<ExpiryShortcut>) -> some View {
        HStack(spacing: .space8) {
            ForEach(shown, id: \.self) { shortcut in
                Button(shortcut.title) { store.send(.expiryDaysButtonTapped(shortcut.rawValue)) }
                    .buttonStyle(.ds(.secondary, size: .small))
                    .fixedSize()
            }
        }
    }
}

public struct ShareAudiencePopover: View {
    @Bindable var store: StoreOf<EditShareFeature>
    let onCancel: () -> Void

    public init(store: StoreOf<EditShareFeature>, onCancel: @escaping () -> Void) {
        self.store = store
        self.onCancel = onCancel
    }

    public var body: some View {
        ShareEditPopover(store: store, onSave: { store.send(.saveButtonTapped) }, onCancel: onCancel) {
            Text(L10n.CreateShare.sectionWhoCanAccess)
                .type(.body2(.bold))
                .accessibilityAddTraits(.isHeader)
            DSSegmentedControl(
                L10n.CreateShare.sectionWhoCanAccess,
                options: ShareTarget.allCases,
                selection: $store.target.sending(\.targetChanged),
                isFullWidth: true
            ) { $0.title }
            if store.target == .users {
                ShareUserSearch(
                    users: Array(store.shareableUsers),
                    selectedUserIDs: store.selectedUserIDs,
                    usersPhase: store.usersPhase,
                    onRetry: { store.send(.targetChanged(.users)) },
                    onToggleUser: { store.send(.userToggled($0)) }
                )
            } else {
                Text(store.target.hint)
                    .type(.caption(.regular), style: .secondary)
            }
        }
    }
}

public struct SharePasswordPopover: View {
    @Bindable var store: StoreOf<EditShareFeature>
    let onCancel: () -> Void

    public init(store: StoreOf<EditShareFeature>, onCancel: @escaping () -> Void) {
        self.store = store
        self.onCancel = onCancel
    }

    public var body: some View {
        ShareEditPopover(
            store: store,
            isSaveEnabled: store.isSaveEnabled && !store.isPasswordMissing,
            onSave: { store.send(.saveButtonTapped) },
            onCancel: onCancel
        ) {
            Toggle(isOn: $store.isPasswordEnabled.sending(\.wantsPasswordChanged)) {
                Text(L10n.CreateShare.togglePasswordProtect)
                    .type(.body2(.bold))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .toggleStyle(.regularSwitch)
            if store.isPasswordEnabled {
                DSSecureField(
                    L10n.Common.password,
                    text: $store.newPassword.sending(\.newPasswordChanged),
                    prompt: Text(L10n.Common.password),
                    textType: .body3(.regular)
                )
                .textContentType(.newPassword)
                if store.share.hasPassword {
                    DSNote(L10n.EditShare.passwordKeepHint, kind: .info)
                }
            }
        }
    }
}

@MainActor
private func editPreviewStore(_ share: Share) -> StoreOf<EditShareFeature> {
    Store(initialState: EditShareFeature.State(serverURL: sharedPreviewServerURL, share: share, now: .now)) {
        EditShareFeature()
    } withDependencies: { $0.filesClient = .previewValue }
}

#Preview("Link expires") {
    ShareExpiryPopover(store: editPreviewStore(Share.previewSharedByMe[1]), onCancel: {})
}

#Preview("Who can access") {
    ShareAudiencePopover(store: editPreviewStore(Share.previewSharedByMe[0]), onCancel: {})
}

#Preview("Password") {
    SharePasswordPopover(store: editPreviewStore(Share.previewSharedByMe[0]), onCancel: {})
}
