#if os(iOS)
    import AppStorageKeys
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSupport
    import Localization
    import SwiftUI

    struct EditShareExpirySection: View {
        @Bindable var store: StoreOf<EditShareFeature>

        @AppStorage(AppStorageKeys.dateDisplayFormat) private var dateFormatRaw = DateDisplayFormat.system.rawValue

        private var dateFormat: DateDisplayFormat {
            DateDisplayFormat(rawValue: dateFormatRaw) ?? .system
        }

        var body: some View {
            Section {
                DSChoiceChips(
                    EditShareFeature.ExpiryPreset.allCases,
                    selected: store.expiryPreset,
                    title: \.title
                ) { preset in
                    store.send(.expiryPresetButtonTapped(preset), animation: DSMotion.stateFade)
                }
                .dimmedWhenDisabled()
                .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
                if store.isExpiryEnabled {
                    DatePicker(
                        L10n.CreateShare.fieldDate,
                        selection: $store.expiresAt.sending(\.expiresAtChanged),
                        in: store.openedAt...,
                        displayedComponents: [.date, .hourAndMinute]
                    )
                    .datePickerStyle(.compact)
                    .tint(Color.accent)
                }
            } header: {
                DSFieldLabel(L10n.CreateShare.summaryExpires).listTitleEdge()
            } footer: {
                footer
            }
        }

        @ViewBuilder
        private var footer: some View {
            if let error = store.fieldError, error == .pastExpiration {
                DSNote(error.message, kind: .error)
            } else if store.isExpired, let oldDate = store.share.expiresAt {
                Text(L10n.Shared.expiredFooter(dateFormat.string(from: oldDate)))
                    .type(.body3(.regular), style: .secondary)
            } else if store.isExpiryEnabled {
                Text(L10n.Shared.daysLeft(store.daysLeft)).type(.body3(.regular), style: .secondary)
            } else {
                Text(L10n.EditShare.neverFooter).type(.body3(.regular), style: .secondary)
            }
        }
    }

    private struct ExpiryPreview: View {
        let store: StoreOf<EditShareFeature>

        var body: some View {
            DSGroupedList {
                EditShareExpirySection(store: store)
            }
            .sharedSheetList()
        }
    }

    @MainActor
    private func expiryPreview(
        expiresAt: Date?,
        mutate: (inout EditShareFeature.State) -> Void = { _ in }
    ) -> some View {
        ExpiryPreview(
            store: editSharePreviewStore(.previewCard(expiresAt: expiresAt), mutate: mutate)
        )
    }

    #Preview("Never") {
        expiryPreview(expiresAt: nil)
    }

    #Preview("Custom, calendar open, dark") {
        expiryPreview(expiresAt: Date().addingTimeInterval(86_400 * 12))
            .preferredColorScheme(.dark)
    }

    #Preview("Expired") {
        expiryPreview(expiresAt: Date().addingTimeInterval(-86_400 * 9))
    }

    #Preview("Past date error") {
        expiryPreview(expiresAt: Date().addingTimeInterval(86_400 * 3)) {
            $0.fieldError = .pastExpiration
        }
    }

    #Preview("Large type") {
        expiryPreview(expiresAt: Date().addingTimeInterval(86_400 * 7))
            .dynamicTypeSize(.accessibility2)
    }
#endif
