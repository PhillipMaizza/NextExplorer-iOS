import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

private enum Metrics {
    static let ruleSpacing: CGFloat = .space24
}

/// Admin only editor for the server's path access rules, pushed from the Settings admin
/// section. Mirrors the web client's `SettingsAccessControl.vue`.
public struct AccessRulesView: View {
    @Bindable var store: StoreOf<AccessRulesFeature>

    public init(store: StoreOf<AccessRulesFeature>) {
        self.store = store
    }

    public var body: some View {
        FirstLoadGate(isLoading: store.isLoadingFirstTime) {
            ScrollView {
                VStack(alignment: .leading, spacing: ServerSettingsMetrics.contentSpacing) {
                    if store.isUnavailable {
                        DSNote(L10n.AccessRules.unavailable, kind: .error)
                    } else if let message = store.phase.errorMessage, store.drafts.isEmpty {
                        EmptyGuide(title: L10n.Common.loadFailedTitle, isEmbedded: true) {
                            EmptyGuideTile(icon: IconKit.error, tone: .negative)
                        } detail: {
                            GuideBody(message)
                            GuideButton(L10n.Common.retry) { store.send(.onAppear) }
                                .padding(.top, .space4)
                        }
                    } else if !store.isLoadingFirstTime {
                        if store.drafts.isEmpty {
                            emptyState
                        } else {
                            ForEach(store.drafts) { rule in
                                ruleCard(rule)
                            }
                        }

                        if !store.drafts.isEmpty {
                            Button {
                                store.send(.addRuleButtonTapped, animation: DSMotion.listDiff)
                            } label: {
                                DSButtonLabel(L10n.AccessRules.addRule, icon: IconKit.plus)
                            }
                            .buttonStyle(.ds(.secondary, width: .full))
                        }

                        if let error = store.errorMessage ?? store.pathError ?? store.phase.errorMessage {
                            DSNote(error, kind: .error)
                        }

                        if store.isDirty {
                            DSSaveButton(
                                L10n.AccessRules.saveButton,
                                isSaving: store.isSaving,
                                isDirty: store.isDirty,
                                isEnabled: store.isSaveEnabled
                            ) {
                                store.send(.saveButtonTapped)
                            }
                            .padding(.top, .space4)
                            .formActionAlignment()
                        }
                    }
                }
                .padding(.horizontal, ServerSettingsMetrics.horizontalPadding)
                .padding(.vertical, ServerSettingsMetrics.contentSpacing)
            }
        }
        .backgroundGradient(bottomEdge: .faded)
        .navigationTitle(L10n.AccessRules.navigationTitle)
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            if !store.drafts.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    InfoSheetButton(title: L10n.AccessRules.navigationTitle, message: L10n.AccessRules.subtitle)
                }
            }
        }
        .onAppear { store.send(.onAppear) }
    }

    private var emptyState: some View {
        EmptyGuide(title: L10n.AccessRules.empty, isEmbedded: true) {
            EmptyGuideTile(icon: IconKit.accessRules)
        } detail: {
            GuideBody(L10n.AccessRules.emptyHint)
            DSNote(L10n.AccessRules.subtitle, kind: .info)
            GuideButton(L10n.AccessRules.addRule) {
                store.send(.addRuleButtonTapped, animation: DSMotion.listDiff)
            }
            .padding(.top, .space4)
        }
    }

    private func pathField(_ rule: AccessRule) -> some View {
        VStack(alignment: .leading, spacing: .space4) {
            DSFieldLabel(L10n.AccessRules.pathLabel)
            DSTextField(
                L10n.AccessRules.pathLabel,
                text: $store[pathOf: rule.id],
                prompt: Text(L10n.AccessRules.pathPlaceholder)
            )
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .environment(\.hasOuterFieldLabel, true)
            .onSubmit { store.send(.saveButtonTapped) }
        }
    }

    private func removeButton(_ rule: AccessRule) -> some View {
        HStack {
            Spacer()
            Button(role: .destructive) {
                store.send(.removeRule(id: rule.id), animation: DSMotion.listDiff)
            } label: {
                Text(L10n.AccessRules.remove).type(.body2(.semibold))
                    .foregroundStyle(Color.negative)
            }
            .buttonStyle(DSPressableButtonStyle())
        }
    }

    private func ruleCard(_ rule: AccessRule) -> some View {
        VStack(alignment: .leading, spacing: Metrics.ruleSpacing) {
            pathField(rule)

            VStack(alignment: .leading, spacing: .space8) {
                DSToggleRow(
                    title: L10n.AccessRules.recursive,
                    isOn: $store[isRecursiveOf: rule.id]
                )
                Divider()
                ChoiceRowList(
                    items: AccessRule.Permission.allCases,
                    title: \.title,
                    isSelected: { store.state[permissionOf: rule.id] == $0 },
                    onSelect: { $store[permissionOf: rule.id].wrappedValue = $0 }
                )
            }

            removeButton(rule)
        }
        .padding(.space16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: .radiusCard).fill(Color.backgroundSecondary))
    }
}

private extension AccessRulesFeature.State {
    static func preview(
        rules: [AccessRule],
        loaded: Bool = true,
        error: String? = nil
    ) -> Self {
        var state = AccessRulesFeature.State(serverURL: ServerSettingsPreview.serverURL)
        if loaded {
            state.loaded = rules
        }
        state.phase = loaded ? .loaded : .idle
        state.drafts = IdentifiedArray(uniqueElements: rules)
        state.errorMessage = error
        return state
    }
}

#Preview("Rules") {
    NavigationStack {
        AccessRulesView(
            store: Store(
                initialState: .preview(rules: [
                    AccessRule(id: "1", path: "Documents/Reports", isRecursive: true, permission: .readOnly),
                    AccessRule(id: "2", path: "Private", isRecursive: false, permission: .hidden),
                ])
            ) { AccessRulesFeature() }
        )
    }
}

#Preview("Path outside the volumes") {
    NavigationStack {
        AccessRulesView(
            store: Store(
                initialState: .preview(rules: [
                    AccessRule(id: "1", path: "../Reports", isRecursive: true, permission: .readOnly),
                ])
            ) { AccessRulesFeature() }
        )
    }
}

#Preview("Empty") {
    NavigationStack {
        AccessRulesView(
            store: Store(initialState: .preview(rules: [AccessRule]())) { AccessRulesFeature() }
        )
    }
}
