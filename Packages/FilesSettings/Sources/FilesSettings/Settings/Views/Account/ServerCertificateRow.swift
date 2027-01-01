import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import NXTSwiftUI
import SwiftUI

struct ServerCertificateActions {
    let onCheck: @MainActor @Sendable () -> Void
    let onTrust: @MainActor @Sendable () -> Void
    let onDismiss: @MainActor @Sendable () -> Void
}

extension StoreOf<ServerCertificateFeature> {
    var actions: ServerCertificateActions {
        ServerCertificateActions(
            onCheck: { self.send(.checkButtonTapped) },
            onTrust: { self.send(.trustButtonTapped) },
            onDismiss: { self.send(.dismissed) }
        )
    }
}

struct ServerCertificateRow: View {
    let phase: ServerCertificateFeature.Phase
    let actions: ServerCertificateActions

    var body: some View {
        Label {
            HStack(spacing: .space8) {
                ServerCertificateText(phase: phase)
                Spacer(minLength: .zero)
                ServerCertificateButton(phase: phase, actions: actions)
            }
        } icon: {
            IconKit.certificate
                .iconFrame(.size20)
                .foregroundStyle(Color.secondaryDS)
        }
    }
}

struct RegularServerCertificateGroup: View {
    let phase: ServerCertificateFeature.Phase
    let actions: ServerCertificateActions

    var body: some View {
        FormGroup(L10n.ServerCertificate.header) {
            FormRows {
                FormRow {
                    ServerCertificateText(phase: phase)
                } control: {
                    ServerCertificateButton(phase: phase, actions: actions)
                }
            }
        }
    }
}

private struct ServerCertificateText: View {
    let phase: ServerCertificateFeature.Phase

    var body: some View {
        VStack(alignment: .leading, spacing: .space2) {
            Text(L10n.ServerCertificate.title).type(.body2(.regular), style: .primaryOnSurface)
            switch phase {
            case .trusted: Text(L10n.ServerCertificate.trusted).type(.body3(.regular), style: .secondary)
            case .unreachable: Text(L10n.ServerCertificate.unreachable).type(.body3(.regular), style: .error)
            case .notSaved: Text(L10n.ServerCertificate.notSaved).type(.body3(.regular), style: .error)
            case .idle, .checking, .untrusted, .changed: EmptyView()
            }
        }
    }
}

private struct ServerCertificateButton: View {
    let phase: ServerCertificateFeature.Phase
    let actions: ServerCertificateActions

    var body: some View {
        Button(L10n.ServerCertificate.check, action: actions.onCheck)
            .buttonStyle(.ds(.secondary, size: .small, isLoading: phase == .checking))
            .disabled(phase == .checking)
            .dsAlert(isPresented: .shown(phase.offered != nil, onDismiss: actions.onDismiss)) {
                phase.question(onTrust: actions.onTrust, onDismiss: actions.onDismiss)
            }
    }
}

extension ServerCertificateFeature.Phase {
    var isChanged: Bool {
        self.is(\.changed)
    }

    @MainActor
    func question(onTrust: @escaping () -> Void, onDismiss: @escaping () -> Void) -> DSAlertSheet {
        DSAlertSheet(
            icon: .warning,
            title: isChanged ? L10n.ServerCertificate.changedTitle : L10n.Login.trustCertificateTitle,
            message: message,
            code: offered?.fingerprintLines,
            confirmTitle: isChanged ? L10n.ServerCertificate.trustNew : L10n.Login.trustCertificateButton,
            dismissTitle: L10n.Dialog.dontTrust,
            role: isChanged ? .reversible : .standard,
            onConfirm: onTrust,
            onDismiss: onDismiss
        )
    }

    private var message: String {
        switch self {
        case let .untrusted(certificate):
            L10n.Login.trustCertificateMessage(certificate.subject, "").trimmed
        case let .changed(certificate):
            L10n.ServerCertificate.changedMessage(certificate.subject, "").trimmed
        case .idle, .checking, .trusted, .unreachable, .notSaved:
            ""
        }
    }
}

@MainActor
private func rowPreview(_ phase: ServerCertificateFeature.Phase) -> some View {
    DSGroupedList {
        ServerCertificateRow(phase: phase, actions: .init(onCheck: {}, onTrust: {}, onDismiss: {}))
    }
}

#Preview("Not checked") { rowPreview(.idle) }

#Preview("Checking") { rowPreview(.checking) }

#Preview("Trusted, dark") { rowPreview(.trusted).preferredColorScheme(.dark) }

#Preview("Unreachable") { rowPreview(.unreachable) }
