import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

struct SettingsSaveBar: View {
    let saveTitle: String
    var discardTitle = L10n.TrashSettings.discardButton
    let isSaving: Bool
    let isSaveEnabled: Bool
    let isDirty: Bool
    var errorMessage: String?
    let onSave: () -> Void
    let onDiscard: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var layout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: .space8))
            : AnyLayout(HStackLayout(spacing: .space12))
    }

    var body: some View {
        VStack(spacing: .space8) {
            if let errorMessage {
                DSNote(
                    errorMessage,
                    kind: .error,
                    title: isDirty
                        ? L10n.Common.saveFailedTitle
                        : L10n.Common.loadFailedTitle
                )
            }
            buttons
        }
        .padding(.horizontal, ServerSettingsMetrics.horizontalPadding)
        .padding(.top, errorMessage == nil ? .zero : .space8)
        .padding(.bottom, .space8)
        .dsBottomBarBackground(isShown: isDirty || isSaving || errorMessage != nil)
        .animation(DSMotion.stateFade, value: isDirty)
        .animation(DSMotion.stateFade, value: errorMessage)
    }

    private var buttons: some View {
        layout {
            if isDirty || isSaving {
                Button(discardTitle, action: onDiscard)
                    .buttonStyle(.ds(.secondary, width: .full))
                    .disabled(isSaving)
                    .padding(.vertical, .space8)
            }
            DSSaveButton(
                saveTitle,
                isSaving: isSaving,
                isDirty: isDirty,
                isEnabled: isSaveEnabled,
                action: onSave
            )
            .padding(.vertical, .space8)
        }
    }
}

extension View {
    func settingsSaveBar(_ bar: SettingsSaveBar, isShown: Bool = true) -> some View {
        safeAreaInset(edge: .bottom, spacing: .zero) {
            if isShown {
                bar.liftsToasts()
            }
        }
        #if os(iOS)
        .modifier(UnsavedPageGuard(bar: bar))
        #endif
    }
}

#if os(iOS)
    private struct UnsavedPageGuard: ViewModifier {
        enum Step {
            case staying
            case asking
            case saving
        }

        let bar: SettingsSaveBar
        @State private var step = Step.staying
        @Environment(\.dismiss) private var dismiss

        func body(content: Content) -> some View {
            content
                .navigationBarBackButtonHidden(bar.isDirty)
                .toolbar {
                    if bar.isDirty {
                        ToolbarItem(placement: .topBarLeading) {
                            Button { step = .asking } label: {
                                IconKit.back.foregroundStyle(Color.primaryDS)
                            }
                            .accessibilityLabel(L10n.Common.back)
                        }
                    }
                }
                .background {
                    if bar.isDirty {
                        SwipeBackEnabler(canGoBack: { false }, onBlocked: { step = .asking })
                    }
                }
                .dsAlert(isShown: step == .asking) {
                    .unsavedChanges(
                        canSave: bar.isSaveEnabled,
                        onSave: {
                            step = .saving
                            bar.onSave()
                        },
                        onDiscard: {
                            step = .staying
                            bar.onDiscard()
                            dismiss()
                        },
                        onCancel: { step = .staying }
                    )
                }
                .onChange(of: bar.isSaving) { _, isSaving in
                    guard !isSaving, step == .saving else { return }
                    step = .staying
                    if !bar.isDirty {
                        dismiss()
                    }
                }
        }
    }
#endif

#Preview("Unsaved changes") {
    Color.backgroundPrimary.settingsSaveBar(SettingsSaveBar(
        saveTitle: SampleName.saveChanges,
        isSaving: false,
        isSaveEnabled: true,
        isDirty: true,
        onSave: {},
        onDiscard: {}
    ))
}

#Preview("Nothing to save") {
    Color.backgroundPrimary.settingsSaveBar(SettingsSaveBar(
        saveTitle: SampleName.saveChanges,
        isSaving: false,
        isSaveEnabled: false,
        isDirty: false,
        onSave: {},
        onDiscard: {}
    ))
}

#Preview("Saving, dark") {
    Color.backgroundPrimary.settingsSaveBar(SettingsSaveBar(
        saveTitle: SampleName.saveChanges,
        isSaving: true,
        isSaveEnabled: false,
        isDirty: true,
        onSave: {},
        onDiscard: {}
    ))
    .preferredColorScheme(.dark)
}
