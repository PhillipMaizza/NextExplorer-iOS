import SwiftUI

public struct DSSaveButton: View {
    enum Phase: Equatable {
        case idle
        case saving
        case saved

        static func after(isSaving: Bool, isDirty: Bool) -> Phase {
            isSaving ? .saving : isDirty ? .idle : .saved
        }
    }

    private let title: String
    private let isSaving: Bool
    private let isDirty: Bool
    private let isSaveEnabled: Bool
    private let action: () -> Void
    @State private var phase: Phase

    private static var savedHold: Duration {
        .milliseconds(1200)
    }

    public init(
        _ title: String,
        isSaving: Bool,
        isDirty: Bool,
        isEnabled: Bool,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.isSaving = isSaving
        self.isDirty = isDirty
        isSaveEnabled = isEnabled
        self.action = action
        _phase = State(initialValue: isSaving ? .saving : .idle)
    }

    public var body: some View {
        if isDirty || phase != .idle {
            button
        }
    }

    private var button: some View {
        DSAnimatedButton(phase: phase, isCollapsed: phase != .idle, action: action) {
            ZStack {
                switch phase {
                case .idle:
                    Text(title)
                        .type(.label3)
                        .foregroundStyle(DSButtonStyle.primary.foregroundColor)
                case .saving:
                    DSSpinner(size: .small, color: DSButtonStyle.primary.foregroundColor)
                case .saved:
                    IconKit.checkmark
                        .iconFrame(.iconSmall)
                        .bold()
                        .foregroundStyle(DSButtonStyle.primary.foregroundColor)
                }
            }
        }
        .disabled(!isSaveEnabled && phase == .idle)
        .accessibilityLabel(title)
        .onChange(of: isSaving) {
            phase = .after(isSaving: isSaving, isDirty: isDirty)
        }
        .task(id: phase) {
            guard phase == .saved, await (try? DSMotion.waitForStep(Self.savedHold)) != nil else { return }
            phase = .idle
        }
        .hapticFeedback(.success, trigger: phase) { _, new in new == .saved }
    }
}

#Preview("Saving") {
    DSSaveButton("Save changes", isSaving: true, isDirty: true, isEnabled: false) {}
        .padding()
}
