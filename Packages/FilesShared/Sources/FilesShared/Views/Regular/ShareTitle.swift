import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesShareLinks
import FilesSupport
import Localization
import NXTSwiftUI
import SwiftUI

private enum Metrics {
    static let hoverInset: CGFloat = .space4
    static let nameLines = 3
    static let subtitleLines = 2
}

struct ShareTitle: View {
    let store: StoreOf<SharedFeature>
    let name: String
    let subtitle: String
    let share: Share?
    let isEditable: Bool

    @State private var isHovering = false
    @FocusState private var isFieldFocused: Bool

    private var editStore: StoreOf<EditShareFeature>? {
        guard store.edit?.presentation == .popover(.label), store.edit?.share.id == share?.id else { return nil }
        return store.scope(state: \.edit, action: \.edit.presented)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: .space4) {
            title
            if let editStore {
                labelField(editStore)
            } else {
                Text(subtitle)
                    .type(.body3(.regular), style: .secondary)
                    .lineLimit(Metrics.subtitleLines)
                    .truncationMode(.middle)
            }
        }
    }

    private func labelField(_ editStore: StoreOf<EditShareFeature>) -> some View {
        TextField(
            L10n.CreateShare.sectionLabel,
            text: .forwarding(editStore.label, to: { editStore.send(.labelChanged($0)) }),
            prompt: Text(L10n.CreateShare.sectionLabel).foregroundStyle(Color.tertiaryText)
        )
        .textFieldStyle(.plain)
        .type(.body2(.regular))
        .settledFocus(
            $isFieldFocused,
            isEditing: { store.edit?.presentation == .popover(.label) },
            onLoss: { editStore.send(.labelEditEnded) }
        )
        .padding(.horizontal, Metrics.hoverInset)
        .regularFieldChrome(isFocused: isFieldFocused, size: .flexible)
        .padding(.horizontal, -Metrics.hoverInset)
        .disabled(editStore.isSaving)
        .onSubmit { editStore.send(.labelEditEnded) }
        .onEscape { store.send(.editPopoverDismissed) }
    }

    @ViewBuilder
    private var title: some View {
        if isEditable, let share {
            Text(name)
                .type(.headline4)
                .lineLimit(Metrics.nameLines)
                .padding(.horizontal, Metrics.hoverInset)
                .background(
                    RoundedRectangle(cornerRadius: .radiusSmall, style: .continuous)
                        .fill(isHovering ? Color.regularRow : Color.clear)
                )
                .padding(.horizontal, -Metrics.hoverInset)
                .contentShape(Rectangle())
                .onHover { isHovering = $0 }
                .onTapGesture { store.send(.editPopoverButtonTapped(share, .label)) }
                .accessibilityAddTraits(.isButton)
                .accessibilityHint(L10n.Browse.renameTitle)
        } else {
            Text(name)
                .type(.headline4)
                .lineLimit(Metrics.nameLines)
                .regularTextSelection()
        }
    }
}

#Preview("Title") {
    ShareTitle(
        store: Store(initialState: sharedPreviewState()) { SharedFeature() },
        name: "Team Roadmap",
        subtitle: "Shared with everyone",
        share: Share.previewSharedByMe[0],
        isEditable: true
    )
    .padding(InspectorMetrics.padding)
    .frame(width: InspectorMetrics.width)
}
