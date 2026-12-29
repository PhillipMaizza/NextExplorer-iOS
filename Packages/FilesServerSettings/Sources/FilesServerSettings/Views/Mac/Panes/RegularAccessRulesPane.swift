import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import FolderPickerFeature
import Localization
import SwiftUI

private enum Metrics {
    static let rowHeight: CGFloat = .size64
    static let permissionWidth: CGFloat = 150
    static let folderMinWidth: CGFloat = 160
}

public struct RegularAccessRulesPane: View {
    @Bindable var store: StoreOf<AccessRulesFeature>

    public init(store: StoreOf<AccessRulesFeature>) {
        self.store = store
    }

    #if os(macOS)
        @FocusState private var focusedRuleID: AccessRule.ID?
    #endif

    private var errorMessage: String? {
        store.pathError
    }

    public var body: some View {
        Group {
            if let failure = store.phase.errorMessage {
                RegularSettingsFailedCard(message: failure) { store.send(.onAppear) }
            } else if store.showsEmptyGuide {
                emptyGuide
            } else {
                FormPage {
                    if store.isUnavailable {
                        DSNote(L10n.AccessRules.unavailable, kind: .info)
                    } else if store.isLoadingFirstTime {
                        ruleRows(ServerSettingsPlaceholder.rules).skeletonPage()
                    } else {
                        if !store.drafts.isEmpty {
                            ruleRows(store.drafts.elements)
                        }
                        if let errorMessage {
                            DSNote(errorMessage, kind: .error)
                        }
                    }
                }
            }
        }
        .disabled(store.isSaving)
        .onAppear { store.send(.onAppear) }
        #if os(iOS)
            .sheet(item: $store.scope(state: \.folderPicker, action: \.folderPicker)) {
                DestinationPickerView(store: $0)
            }
        #else
            .onChange(of: store.drafts.last?.id) { _, id in
                if let id, store.drafts[id: id]?.path.isEmpty == true {
                    focusedRuleID = id
                }
            }
        #endif
    }

    private var emptyGuide: some View {
        EmptyGuide(title: L10n.AccessRules.empty) {
            EmptyGuideTile(icon: IconKit.accessRules)
        } detail: {
            EmptyGuideBullet(
                icon: IconKit.lock,
                text: L10n.EmptyGuide.accessRulesReadOnly(L10n.AccessRules.permissionReadOnly)
            )
            EmptyGuideBullet(
                icon: IconKit.eyeSlash,
                text: L10n.EmptyGuide.accessRulesHidden(L10n.AccessRules.permissionHidden)
            )
            Button(L10n.AccessRules.addRule) { store.send(.addRuleButtonTapped, animation: DSMotion.listDiff) }
                .buttonStyle(.ds(.primary))
                .padding(.top, .space4)
        }
    }

    private func ruleRows(_ rules: [AccessRule]) -> some View {
        FormGroup {
            ForEach(rules) { ruleRow($0) }
        }
    }

    private func ruleRow(_ rule: AccessRule) -> some View {
        #if os(macOS)
            FormRow {
                pathField(rule)
            } control: {
                ruleControls(rule)
            }
            .frame(minHeight: Metrics.rowHeight)
        #else
            ViewThatFits(in: .horizontal) {
                HStack(spacing: .space16) {
                    folderButton(rule)
                        .frame(minWidth: Metrics.folderMinWidth, maxWidth: .infinity, alignment: .leading)
                    ruleControls(rule)
                        .fixedSize()
                }
                VStack(alignment: .leading, spacing: .space12) {
                    folderButton(rule)
                    ruleControls(rule)
                }
            }
            .padding(.horizontal, .space16)
            .padding(.vertical, .space12)
        #endif
    }

    #if os(macOS)
        private func pathField(_ rule: AccessRule) -> some View {
            DSTextField(
                L10n.AccessRules.pathLabel,
                text: $store[pathOf: rule.id],
                prompt: L10n.AccessRules.pathPlaceholder
            )
            .autocorrectionDisabled()
            .focused($focusedRuleID, equals: rule.id)
        }
    #else
        private func folderButton(_ rule: AccessRule) -> some View {
            Button { store.send(.folderButtonTapped(rule.id)) } label: {
                HStack(spacing: .space12) {
                    ItemTile(name: "", isDirectory: true)
                    Text(rule.isBlank ? L10n.Uploads.reviewChooseFolder : PersonalSpace.trail(rule.path))
                        .type(.body2(.semibold), style: .primaryOnSurface)
                        .lineLimit(1)
                        .truncationMode(.head)
                    IconKit.chevronRight
                        .iconFrame(.size12)
                        .foregroundStyle(Color.secondaryDS)
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(DSPressableButtonStyle())
            .accessibilityHint(L10n.ShareUpload.folderLabel)
        }
    #endif

    private func ruleControls(_ rule: AccessRule) -> some View {
        let permission = store.drafts[id: rule.id]?.permission ?? .readWrite
        return HStack(spacing: .space12) {
            DSPopup(
                L10n.MacSettings.permission,
                valueLabel: permission.title,
                selection: $store[permissionOf: rule.id],
                shouldFillWidth: true
            ) {
                ForEach(AccessRule.Permission.allCases, id: \.self) { option in
                    Text(option.title).tag(option)
                }
            }
            .frame(width: Metrics.permissionWidth)
            .popupsMatchFields()
            Toggle(L10n.AccessRules.recursive, isOn: $store[isRecursiveOf: rule.id])
                .toggleStyle(.regularCheckbox)
                .fixedSize()
            #if os(iOS)
                Spacer(minLength: .zero)
            #endif
            Button(L10n.AccessRules.remove, role: .destructive) {
                store.send(.removeRule(id: rule.id), animation: DSMotion.listDiff)
            }
            .buttonStyle(.ds(.secondary, size: .small))
            .fixedSize()
        }
    }
}

#Preview("Access rules") {
    var state = AccessRulesFeature
        .State(serverURL: ServerSettingsPreview.serverURL)
    let rules = [
        AccessRule(id: "1", path: "Documents/Reports", isRecursive: true, permission: .readOnly),
        AccessRule(id: "2", path: "Private", isRecursive: false, permission: .hidden),
    ]
    state.drafts = IdentifiedArray(uniqueElements: rules)
    state.loaded = state.drafts
    state.phase = .loaded
    return RegularAccessRulesPane(store: Store(initialState: state) { AccessRulesFeature() })
        .previewCanvas(.settingsWindow)
}

#Preview("Path outside the volumes") {
    var state = AccessRulesFeature
        .State(serverURL: ServerSettingsPreview.serverURL)
    let rule = AccessRule(id: "1", path: "../Reports", isRecursive: true, permission: .readOnly)
    state.loaded = []
    state.drafts = [rule]
    state.phase = .loaded
    return RegularAccessRulesPane(store: Store(initialState: state) { AccessRulesFeature() })
        .previewCanvas(.settingsWindow)
}
