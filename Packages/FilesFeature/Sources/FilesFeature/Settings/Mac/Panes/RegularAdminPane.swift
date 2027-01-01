import DesignSystem
import Localization
import SwiftUI

struct RegularAdminPane<Content: View>: View {
    let isUnavailable: Bool
    let unavailableMessage: String
    var failureMessage: String?
    let isLoadingFirstTime: Bool
    let onAppear: () -> Void
    @ViewBuilder let content: () -> Content

    private enum Phase {
        case unavailable
        case failed
        case loading
        case loaded
    }

    private var phase: Phase {
        if isUnavailable {
            return .unavailable
        }
        if failureMessage != nil {
            return .failed
        }
        return isLoadingFirstTime ? .loading : .loaded
    }

    var body: some View {
        FormPage {
            Group {
                switch phase {
                case .unavailable:
                    DSNote(unavailableMessage, kind: .info)
                case .failed:
                    DSNote(failureMessage ?? "", kind: .error, actionTitle: L10n.Common.retry, action: onAppear)
                case .loading:
                    DSSpinner(size: .small)
                        .frame(maxWidth: .infinity)
                case .loaded:
                    content()
                }
            }
        }
        .onAppear(perform: onAppear)
    }
}

struct RegularExcludedPathsGroups: View {
    let environmentTitle: String
    let additionalTitle: String
    let emptyTitle: String
    let placeholder: String
    let addTitle: String
    let environmentPaths: [String]
    let displayedPaths: [String]
    let checkedPaths: [String]
    @Binding var newPath: String
    let isAddEnabled: Bool
    let isEnabled: Bool
    let onAdd: () -> Void
    let onToggle: (String) -> Void

    var body: some View {
        FormGroup(environmentTitle) {
            if environmentPaths.isEmpty {
                FormRow {
                    Text(emptyTitle).foregroundStyle(Color.regularChromeSecondary)
                } control: {
                    EmptyView()
                }
            }
            ForEach(environmentPaths, id: \.self) { path in
                FormRow {
                    Text(path).monospaced()
                } control: {
                    EmptyView()
                }
            }
        }
        FormGroup(additionalTitle) {
            ForEach(displayedPaths, id: \.self) { path in
                pathRow(path, isExcluded: checkedPaths.contains(path))
            }
            FormRow {
                DSTextField(placeholder, text: $newPath, prompt: placeholder)
                    .autocorrectionDisabled()
                    .onSubmit(onAdd)
            } control: {
                Button(addTitle, action: onAdd)
                    .buttonStyle(.regularDS(.secondary, size: .small))
                    .disabled(!isAddEnabled)
            }
        }
        .disabled(!isEnabled)
    }

    private func pathRow(_ path: String, isExcluded: Bool) -> some View {
        FormRow {
            Text(path)
                .monospaced()
                .strikethrough(!isExcluded)
                .foregroundStyle(isExcluded ? Color.regularChromeText : .regularChromeSecondary)
        } control: {
            if isExcluded {
                Button(L10n.Common.remove, role: .destructive) { onToggle(path) }
                    .buttonStyle(.regularDS(.secondary, size: .small))
            } else {
                Button(addTitle) { onToggle(path) }
                    .buttonStyle(.regularDS(.secondary, size: .small))
            }
        }
    }
}

#Preview("Admin pane, loaded") {
    RegularAdminPane(
        isUnavailable: false,
        unavailableMessage: "Only admins can change this.",
        isLoadingFirstTime: false,
        onAppear: {}
    ) {
        Text("Pane content")
    }
    .padding()
}

#Preview("Admin pane, loading") {
    RegularAdminPane(
        isUnavailable: false,
        unavailableMessage: "Only admins can change this.",
        isLoadingFirstTime: true,
        onAppear: {}
    ) {
        Text("Pane content")
    }
    .padding()
}

#Preview("Admin pane, failed") {
    RegularAdminPane(
        isUnavailable: false,
        unavailableMessage: "Only admins can change this.",
        failureMessage: "Can't reach the server. Check your connection and try again.",
        isLoadingFirstTime: false,
        onAppear: {}
    ) {
        Text("Pane content")
    }
    .padding()
}

#Preview("Admin pane, unavailable") {
    RegularAdminPane(
        isUnavailable: true,
        unavailableMessage: "Only admins can change this.",
        isLoadingFirstTime: false,
        onAppear: {}
    ) {
        Text("Pane content")
    }
    .padding()
}
