import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesShareLinks
import FilesSupport
import Localization
import SwiftUI

private enum Constants {
    static let actionHeight: CGFloat = .size48
}

/// One share in the item sheet: the item, the copy split button, who it reaches, then its facts
/// and Edit and Delete. Edit pushes `EditSharePage` on top of it. With me drops every owner control
/// and says who controls the share. The sheet's root when the item has one share, otherwise pushed
/// from the share list.
struct SharedSharePage: View {
    @Bindable var store: StoreOf<SharedFeature>
    let segment: SharedFeature.Segment
    let item: SharedFeature.Item
    let share: Share
    let isPushed: Bool
    let onCopied: (String) -> Void

    @AppStorage(AppStorageKeys.dateDisplayFormat) private var dateFormatRaw = DateDisplayFormat.system.rawValue
    @State private var directLinkMode: DirectLinkMode = .auto

    private var isByMe: Bool {
        segment == .byMe
    }

    private var isExpired: Bool {
        store.state.isExpired(share)
    }

    private var dateFormat: DateDisplayFormat {
        DateDisplayFormat(rawValue: dateFormatRaw) ?? .system
    }

    private var facts: SharedShareFacts {
        SharedShareFacts(share: share, notice: store.state.expiryNotice(for: share), dateFormat: dateFormat)
    }

    private var badge: ShareBadge? {
        item.badges.first { $0.id == share.id }
    }

    private var title: String {
        isPushed ? share.trimmedLabel ?? item.title : item.title
    }

    var body: some View {
        let facts = facts
        DSGroupedList {
            Section {
                if isByMe {
                    SharedCopyLinkButton(
                        share: share,
                        serverURL: store.serverURL,
                        directLinkMode: directLinkMode,
                        isExpired: isExpired,
                        onCopied: onCopied,
                        onSetNewDate: { store.send(.editButtonTapped(share)) }
                    )
                    .clearRow()
                } else if !isExpired {
                    VStack(spacing: .space8) {
                        Button(L10n.Browse.open) { store.send(.openButtonTapped(share)) }
                            .buttonStyle(.ds(.primary, width: .full))
                        if share.permissions.canDownload {
                            Button(L10n.Common.download) { store.send(.downloadButtonTapped(share)) }
                                .buttonStyle(.ds(.secondary, width: .full))
                        }
                    }
                    .clearRow()
                }
            } header: {
                SharedDetailHero(
                    share: share,
                    iconName: item.name,
                    title: title,
                    subtitle: isByMe ? SharedDetailHero.fullPath(of: share) ?? item.title : nil,
                    serverURL: store.serverURL,
                    isByMe: isByMe,
                    isExpired: isExpired,
                    onClose: isPushed ? nil : { store.send(.detailDismissed) }
                )
                .padding(.horizontal, -ListSectionMetrics.headerInset)
                .textCase(nil)
            }

            if let badge {
                Section {
                    SharedPeopleCircles(badge: badge)
                        .padding(.vertical, .space4)
                } header: {
                    DSFieldLabel(segment.peopleTitle).listTitleEdge()
                }
            }

            Section {
                fact(L10n.Shared.metaAccess, share.accessChoice.title)
                fact(L10n.Common.password, facts.password)
                if isByMe, let note = facts.expiredNote {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: .space8) {
                            Text(facts.expiresTitle).type(.body2(.regular), style: .primaryOnSurface)
                            IconKit.errorFill
                                .iconFrame(.iconSmall)
                                .foregroundStyle(Color.negativeText)
                                .accessibilityHidden(true)
                            Spacer(minLength: .space8)
                            Text(facts.expires).type(.body2(.regular), style: .secondary)
                        }
                        .accessibilityElement(children: .combine)
                        DSNote(note, kind: .error, surface: .text)
                            .padding(.top, .space8)
                    }
                } else {
                    fact(facts.expiresTitle, facts.expires, style: facts.expiresStyle)
                }
                if isByMe, !share.isDirectory {
                    DSMenuPickerRow(selection: $directLinkMode, value: directLinkMode.title) {
                        ForEach(DirectLinkMode.allCases) { Text($0.title).tag($0) }
                    } label: {
                        Text(L10n.CreateShare.directLinkMode)
                            .type(.body2(.regular), style: .primaryOnSurface)
                    }
                    .tint(Color.secondaryDS)
                }
            }

            Section {
                if facts.label != title {
                    fact(L10n.Shared.metaLabel, facts.label)
                }
                fact(segment.dateLabel, facts.created)
                if isByMe {
                    fact(L10n.Shared.metaLastOpened, facts.lastOpened)
                    fact(L10n.Shared.metaDownloads, facts.downloads)
                }
            }

            if isByMe {
                Section {
                    HStack(spacing: .space8) {
                        action(L10n.Common.edit, style: .primaryOnSurface) { store.send(.editButtonTapped(share)) }
                        action(L10n.Common.delete, style: .error) { store.send(.deleteButtonTapped(share)) }
                            .accessibilityIdentifier(AccessibilityIdentifiers.Shared.deleteShare)
                    }
                    .clearRow()
                }
            }
        }
        .sharedSheetList()
        .opacity(store.state.isDeleting(share) ? SharedRowMetrics.deletingOpacity : 1)
        .disabled(store.state.isDeleting(share))
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        #if os(iOS)
            .toolbar(isPushed ? .automatic : .hidden, for: .navigationBar)
            .navigationDestination(item: $store.scope(state: \.edit, action: \.edit)) { editStore in
                EditSharePage(store: editStore)
            }
        #endif
    }

    private func fact(_ label: String, _ value: String, style: Typography.TextStyle = .secondary) -> some View {
        HStack(spacing: .space12) {
            Text(label).type(.body2(.regular), style: .primaryOnSurface)
            Spacer(minLength: .space8)
            Text(value)
                .type(.body2(.regular), style: style)
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }

    private func action(_ title: String, style: Typography.TextStyle, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Text(title)
                .type(.body2(.semibold), style: style)
                .frame(maxWidth: .infinity, minHeight: Constants.actionHeight)
                .background(
                    RoundedRectangle(cornerRadius: .radiusCard, style: .continuous)
                        .fill(Color.backgroundSecondary)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(DSPressableButtonStyle())
    }
}

#Preview("Page: public link expiring soon") {
    sharedDetailPreview(.byMe, "personal:Photos/2026/Vacation Photos")
}

#Preview("Page: people, read and write") {
    sharedDetailPreview(.byMe, "personal:Work/Team Roadmap", pushed: "s5")
}

#Preview("Page: expired") {
    sharedDetailPreview(.byMe, "personal:Design/Brand/Logo final.png")
}

#Preview("Page: deleting") {
    sharedDetailPreview(.byMe, "personal:Finance/Budget 2027.xlsx") { $0.deletingIDs = ["s8"] }
}

#Preview("Page: with me, dark") {
    sharedDetailPreview(.withMe, "w2")
        .preferredColorScheme(.dark)
}

#Preview("Page: large type") {
    sharedDetailPreview(.byMe, "personal:Work/Meeting notes.md")
        .dynamicTypeSize(.accessibility2)
}
