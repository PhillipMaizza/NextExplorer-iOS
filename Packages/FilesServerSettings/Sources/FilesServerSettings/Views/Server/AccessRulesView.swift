import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

/// Admin only editor for the server's path access rules, pushed from the Settings admin
/// section. Mirrors the web client's `SettingsAccessControl.vue`.
public struct AccessRulesView: View {
    @Bindable var store: StoreOf<AccessRulesFeature>

    public init(store: StoreOf<AccessRulesFeature>) {
        self.store = store
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ServerSettingsMetrics.contentSpacing) {
                if store.isUnavailable {
                    AdminOnlyGuide(message: L10n.AccessRules.unavailable)
                } else if let message = store.phase.errorMessage, store.drafts.isEmpty {
                    EmptyGuide(title: L10n.Common.loadFailedTitle, isEmbedded: true) {
                        EmptyGuideTile(icon: IconKit.error, tone: .negative)
                    } detail: {
                        GuideBody(message)
                    } actions: {
                        GuideButton(L10n.Common.retry) { store.send(.onAppear) }
                    }
                } else if store.isLoadingFirstTime {
                    ruleList(ServerSettingsPlaceholder.rules).skeletonPage()
                } else {
                    if store.drafts.isEmpty {
                        emptyState
                    } else {
                        ruleList(store.drafts.elements)
                    }

                    if let error = store.errorMessage ?? store.phase.errorMessage {
                        DSNote(
                            error,
                            kind: .error,
                            title: store.isDirty ? L10n.Common.saveFailedTitle : L10n.Common.loadFailedTitle
                        )
                    }
                }
            }
            .padding(.horizontal, ServerSettingsMetrics.horizontalPadding)
            .padding(.vertical, ServerSettingsMetrics.contentSpacing)
        }
        .guideAlignment(isGuideShown: store.isUnavailable || (store.drafts.isEmpty && !store.isLoadingFirstTime))
        .backgroundGradient(bottomEdge: .faded)
        .navigationTitle(L10n.AccessRules.navigationTitle)
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            if !store.isUnavailable {
                ToolbarItem(placement: .topBarTrailing) {
                    InfoSheetButton(title: L10n.AccessRules.navigationTitle, message: L10n.AccessRules.subtitle)
                }
            }
            if !store.drafts.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { store.send(.newRuleButtonTapped) } label: {
                        IconKit.plus.foregroundStyle(Color.primaryDS)
                    }
                    .accessibilityLabel(L10n.AccessRules.addRule)
                }
            }
        }
        .onAppear { store.send(.onAppear) }
        .dsSheet(item: $store.scope(state: \.editor, action: \.editor)) { editorStore in
            AccessRuleSheet(store: editorStore) { store.send(.editor(.dismiss)) }
        }
    }

    private func ruleList(_ rules: [AccessRule]) -> some View {
        DividedCardList(items: rules, dividerInset: AccessRuleRow.textInset) { rule in
            AccessRuleRow(rule: rule) { store.send(.ruleTapped(rule.id)) }
        }
    }

    private var emptyState: some View {
        EmptyGuide(title: L10n.AccessRules.empty, isEmbedded: true) {
            EmptyGuideTile(icon: IconKit.accessRules)
        } detail: {
            GuideBody(L10n.AccessRules.emptyHint)
        } actions: {
            GuideButton(L10n.AccessRules.addRule) {
                store.send(.newRuleButtonTapped)
            }
        }
    }
}

private extension AccessRulesFeature.State {
    static func preview(
        rules: [AccessRule],
        loaded: Bool = true,
        error: String? = nil
    ) -> Self {
        var state = AccessRulesFeature.State(serverURL: ServerSettingsPreview.serverURL)
        state.drafts = IdentifiedArray(uniqueElements: rules)
        if loaded {
            state.loaded = state.drafts
        }
        state.phase = loaded ? .loaded : .idle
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
