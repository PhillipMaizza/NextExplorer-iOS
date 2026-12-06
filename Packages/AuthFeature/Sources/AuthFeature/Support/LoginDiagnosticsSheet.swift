import CoreModels
import DesignSystem
import Localization
import SwiftUI

/// Appears once something on the sign in screen has failed, and opens the log of what the server
/// answered so it can be copied or shared with the developer.
struct LoginDiagnosticsButton: View {
    /// Plain values rather than the log itself: the log compares equal whatever it holds, so
    /// SwiftUI would see an unchanged input and never redraw the button once a failure lands.
    let hasProblem: Bool
    let header: [String]
    let entries: [LoginDiagnostics.Entry]
    let isRow: Bool
    @State private var isPresented = false

    init(diagnostics: LoginDiagnostics, isRow: Bool = false) {
        self.isRow = isRow
        hasProblem = diagnostics.hasProblem
        header = LoginDiagnostics.environmentHeader()
        entries = diagnostics.hasProblem ? diagnostics.entries : []
    }

    var body: some View {
        if hasProblem {
            diagnosticsButton
                .accessibilityIdentifier(AccessibilityIdentifiers.Login.diagnosticsButton)
                .dsSheet(isPresented: $isPresented) {
                    LoginDiagnosticsSheet(header: header, entries: entries, onClose: { isPresented = false })
                }
        }
    }
}

private extension LoginDiagnosticsButton {
    @ViewBuilder
    var diagnosticsButton: some View {
        if isRow {
            DSLinkRow(L10n.Login.troubleTitle, subtitle: L10n.Login.diagnosticsButton, icon: IconKit.document) {
                isPresented = true
            }
        } else {
            MacLoginFooterLink(title: L10n.Login.diagnosticsButton, icon: IconKit.document) {
                isPresented = true
            }
        }
    }
}

struct LoginDiagnosticsSheet: View {
    let header: [String]
    let entries: [LoginDiagnostics.Entry]
    let onClose: () -> Void

    private var text: String {
        LoginDiagnostics.render(header: header, entries: entries)
    }

    private enum Constants {
        static let maxHeightFraction: CGFloat = 0.9
        static let macWidth: CGFloat = 440
        static let closeSize: CGFloat = .size32
    }

    var body: some View {
        #if os(macOS)
            macBody
        #else
            iosBody
        #endif
    }

    #if os(macOS)
        private var macBody: some View {
            VStack(alignment: .leading, spacing: FormSheetMetrics.spacing) {
                HStack {
                    Text(L10n.Login.diagnosticsTitle).type(.headline4)
                    Spacer(minLength: .zero)
                    Button(action: onClose) {
                        IconKit.close
                            .iconFrame(.iconXSmall)
                            .foregroundStyle(Color.macChromeSecondary)
                            .frame(width: Constants.closeSize, height: Constants.closeSize)
                            .background(Circle().fill(Color.macChromeButton))
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.cancelAction)
                    .accessibilityLabel(L10n.Common.close)
                }
                console
                Text(L10n.Login.diagnosticsIntro)
                    .type(.body2(.regular), style: .secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                HStack(spacing: .space8) {
                    ShareLink(item: text) {
                        Label {
                            Text(L10n.Common.share)
                        } icon: {
                            IconKit.share
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.macDS(.outline, size: FormSheetMetrics.buttonSize))
                    Button {
                        PlatformPasteboard.copy(text)
                    } label: {
                        Label {
                            Text(L10n.Common.copy)
                        } icon: {
                            IconKit.copy
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.macDS(.primary, size: FormSheetMetrics.buttonSize))
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding(.space24)
            .frame(width: Constants.macWidth)
            .fittedSheetHeight()
            .macSheetSurface()
            .presentationSizing(.fitted)
        }

        private var console: some View {
            VStack(alignment: .leading, spacing: .space12) {
                HStack {
                    ForEach(header, id: \.self) { line in
                        Text(verbatim: line)
                        if line != header.last {
                            Spacer(minLength: .space8)
                        }
                    }
                }
                .type(.caption(.regular), style: .secondary)
                VStack(alignment: .leading, spacing: .space8) {
                    ForEach(Array(entries.enumerated()), id: \.offset) { _, entry in
                        HStack(alignment: .firstTextBaseline, spacing: .space12) {
                            Circle()
                                .fill(entry.isProblem ? Color.negative : Color.positive)
                                .frame(width: .size6, height: .size6)
                            Text(verbatim: entry.text)
                                .foregroundStyle(entry.isProblem ? Color.negative : Color.macChromeText)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text(entry.timestamp, format: .dateTime.hour().minute().second())
                                .foregroundStyle(Color.macChromeSecondary)
                        }
                    }
                }
                .font(.system(.footnote, design: .monospaced))
                .textSelection(.enabled)
            }
            .padding(.space16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
                    .fill(Color.macChrome)
            )
            .environment(\.colorScheme, .dark)
        }
    #endif

    #if os(iOS)
        private var iosBody: some View {
            DSDynamicHeightSheet(maxHeightFraction: Constants.maxHeightFraction) {
                VStack(alignment: .leading, spacing: .space24) {
                    DSSheetHeader(
                        icon: IconKit.document,
                        title: L10n.Login.diagnosticsTitle,
                        closeAccessibilityLabel: L10n.Common.close,
                        onClose: onClose
                    )
                    Text(L10n.Login.diagnosticsIntro)
                        .type(.body2(.regular), style: .secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(verbatim: text)
                        .font(.system(.footnote, design: .monospaced))
                        .foregroundStyle(Color.primaryDS)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .dsCard()
                }
                .padding(.horizontal, .space24)
                .padding(.vertical, .space24)
            } footer: {
                DSSheetFooter {
                    VStack(spacing: .space12) {
                        DSButton(L10n.Common.copy, icon: IconKit.copy, style: .primary) {
                            PlatformPasteboard.copy(text)
                        }
                        ShareLink(item: text) {
                            Text(L10n.Common.share)
                                .frame(maxWidth: .infinity, minHeight: .size48)
                        }
                        .buttonStyle(.macDS(.outline))
                    }
                }
            }
        }
    #endif
}

#if DEBUG
    private enum PreviewConstants {
        static let header = ["NextExplorer 1.1.4 (1)", "OS: Version 27.0"]
    }

    private var previewDiagnostics: LoginDiagnostics {
        var diagnostics = LoginDiagnostics()
        diagnostics.record("connecting: https, default port", at: .distantPast)
        diagnostics.record(
            "server status: password sign in on, single sign on off, redirected to https false",
            at: .distantPast
        )
        diagnostics.record(
            "sign in: rejected: server answered 401, no account matches that name and password",
            isProblem: true,
            at: .distantPast
        )
        return diagnostics
    }

    #Preview("Sheet") {
        Color.backgroundPrimary
            .ignoresSafeArea()
            .sheet(isPresented: .constant(true)) {
                LoginDiagnosticsSheet(header: PreviewConstants.header, entries: previewDiagnostics.entries, onClose: {})
            }
    }

    #Preview("Sheet, empty log") {
        Color.backgroundPrimary
            .ignoresSafeArea()
            .sheet(isPresented: .constant(true)) {
                LoginDiagnosticsSheet(header: PreviewConstants.header, entries: [], onClose: {})
            }
    }

    #Preview("Button, after a failure") {
        LoginDiagnosticsButton(diagnostics: previewDiagnostics)
            .padding(.space16)
    }

    #Preview("Button, nothing failed (hidden)") {
        LoginDiagnosticsButton(diagnostics: LoginDiagnostics())
            .padding(.space16)
    }
#endif
