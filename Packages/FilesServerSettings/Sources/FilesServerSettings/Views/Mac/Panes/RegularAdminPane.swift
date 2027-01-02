import DesignSystem
import FilesSupport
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
        case failed(String)
        case loading
        case loaded
    }

    private var phase: Phase {
        if isUnavailable {
            return .unavailable
        }
        if let failureMessage {
            return .failed(failureMessage)
        }
        return isLoadingFirstTime ? .loading : .loaded
    }

    var body: some View {
        ZStack {
            switch phase {
            case .unavailable:
                RegularAdminOnlyPage(message: unavailableMessage)
            case let .failed(message):
                RegularSettingsFailedPage(message: message, onRetry: onAppear)
            case .loading:
                FormPage {
                    VStack(alignment: .leading, spacing: .space24) {
                        content()
                    }
                    .skeletonPage()
                }
            case .loaded:
                FormPage { content() }
            }
        }
        .onAppear(perform: onAppear)
    }
}

struct RegularAdminOnlyPage: View {
    let message: String

    var body: some View {
        #if os(macOS)
            FormPage {
                DSNote(message, kind: .info)
            }
        #else
            EmptyGuide(title: L10n.Common.unavailableTitle) {
                EmptyGuideTile(icon: IconKit.shield)
            } detail: {
                GuideBody(message)
            }
        #endif
    }
}

struct RegularSettingsFailedPage: View {
    let message: String
    let onRetry: () -> Void

    var body: some View {
        EmptyGuide(title: L10n.Common.loadFailedTitle) {
            EmptyGuideTile(icon: IconKit.error, tone: .negative)
        } detail: {
            GuideBody(message)
        } actions: {
            GuideButton(L10n.Common.retry, action: onRetry)
        }
        #if os(macOS)
        .frame(maxWidth: .dialogWidthMedium)
        .padding(.space24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        #endif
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
    let onChooseFolder: () -> Void
    let onToggle: (String) -> Void

    var body: some View {
        FormGroup(environmentTitle) {
            if environmentPaths.isEmpty {
                FormRow {
                    Text(emptyTitle).foregroundStyle(Color.secondaryDS)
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
                DSTextField(L10n.ExcludedPaths.newPath, text: $newPath, prompt: placeholder)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .onSubmit(onAdd)
            } control: {
                HStack(spacing: .space8) {
                    Button(addTitle, action: onAdd)
                        .disabled(!isAddEnabled)
                    #if os(iOS)
                        Button(L10n.Uploads.reviewChooseFolder, action: onChooseFolder)
                    #endif
                }
                .buttonStyle(.ds(.secondary, size: .small))
                .fixedSize()
            }
        }
        .disabled(!isEnabled)
    }

    private func pathRow(_ path: String, isExcluded: Bool) -> some View {
        FormRow {
            Text(path)
                .monospaced()
                .strikethrough(!isExcluded)
                .foregroundStyle(isExcluded ? Color.regularChromeText : .secondaryDS)
        } control: {
            if isExcluded {
                Button(L10n.Common.remove, role: .destructive) { onToggle(path) }
                    .buttonStyle(.ds(.secondary, size: .small))
            } else {
                Button(addTitle) { onToggle(path) }
                    .buttonStyle(.ds(.secondary, size: .small))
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
