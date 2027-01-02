import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct LoginDiagnosticsButton: View {
    let isRow: Bool
    let onTap: () -> Void

    var body: some View {
        diagnosticsButton
            .accessibilityIdentifier(AccessibilityIdentifiers.Login.diagnosticsButton)
    }

    @ViewBuilder
    private var diagnosticsButton: some View {
        if isRow {
            DSLinkRow(
                L10n.Login.troubleTitle,
                subtitle: L10n.Login.diagnosticsButton,
                icon: IconKit.document,
                style: .outlined,
                action: onTap
            )
        } else {
            MacLoginFooterLink(
                title: L10n.Login.diagnosticsButton,
                shortTitle: L10n.Login.logShort,
                icon: IconKit.document,
                action: onTap
            )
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
        static let macWidth: CGFloat = 440
        static let visibleEntries = 10
        static let consoleHeight: CGFloat = 320
    }

    #if os(iOS)
        @Environment(\.isRegularLayout) private var isRegularLayout
    #endif

    var body: some View {
        #if os(macOS)
            macBody
        #else
            if isRegularLayout {
                macBody
            } else {
                iosBody
            }
        #endif
    }

    private var macBody: some View {
        VStack(alignment: .leading, spacing: FormSheetMetrics.spacing) {
            HStack {
                Text(L10n.Login.diagnosticsTitle).type(.headline4)
                Spacer(minLength: .zero)
                DSCloseButton(action: onClose)
                    .keyboardShortcut(.cancelAction)
            }
            if entries.count > Constants.visibleEntries {
                ScrollView { console }
                    .frame(height: Constants.consoleHeight)
            } else {
                console
            }
            Text(L10n.Login.diagnosticsIntro)
                .type(.body2(.regular), style: .secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: .space8) {
                ShareLink(item: text) {
                    Label {
                        Text(L10n.Common.share)
                    } icon: {
                        IconKit.share
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.ds(.secondary, size: FormSheetMetrics.buttonSize))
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
                .buttonStyle(.ds(.primary, size: FormSheetMetrics.buttonSize))
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(.space24)
        .frame(width: Constants.macWidth)
        .fittedSheetHeight()
        .regularSheetSurface()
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
                            .foregroundStyle(entry.isProblem ? Color.negative : Color.regularChromeText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(entry.timestamp, format: .dateTime.hour().minute().second())
                            .foregroundStyle(Color.secondaryDS)
                    }
                }
            }
            .type(.body3(.regular))
            .monospaced()
            .textSelection(.enabled)
        }
        .padding(.space16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: .radiusControl, style: .continuous)
                .fill(Color.regularChrome)
        )
        .environment(\.colorScheme, .dark)
    }

    #if os(iOS)
        private var iosBody: some View {
            DSDynamicHeightSheet(maxHeightFraction: DSSheetHeight.tallFraction, isResizable: false) {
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
                    if entries.isEmpty {
                        DSNote(L10n.Login.diagnosticsEmpty, kind: .info)
                    }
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
                        ShareLink(item: text) { DSButtonLabel(L10n.Common.share, icon: IconKit.share) }
                            .buttonStyle(.ds(.primary, width: .full))
                        Button {
                            PlatformPasteboard.copy(text)
                        } label: {
                            DSButtonLabel(L10n.Common.copy, icon: IconKit.copy)
                        }
                        .buttonStyle(.ds(.secondary, width: .full))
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

    #Preview("Button, row") {
        LoginDiagnosticsButton(isRow: true, onTap: {})
            .padding(.space16)
    }

    #Preview("Button, footer link") {
        LoginDiagnosticsButton(isRow: false, onTap: {})
            .padding(.space16)
    }
#endif
