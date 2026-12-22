#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSupport
    import FilesTextViewer
    import Localization
    import SwiftUI

    private enum Metrics {
        static let rawTextSheetWidth: CGFloat = 760
        static let rawTextSheetHeight: CGFloat = 560
        static let buttonSpacing: CGFloat = .space12
        /// The spinner sits just outside the buttons while the file downloads.
        static let workingIndicatorOffset: CGFloat = .space32
    }

    /// An installed app Launch Services says can open a file type.
    /// Toolbar menu on every Mac preview: open in the default app, pick another app, or read the
    /// raw text.
    @MainActor
    private func appItems(_ apps: [MacOpenWithApp], open: @escaping (MacOpenWithApp) -> Void) -> some View {
        ForEach(apps) { app in
            Button { open(app) } label: {
                Label { Text(app.name) } icon: { app.icon }
            }
        }
    }

    struct MacOpenWithMenu: View {
        @State private var store: StoreOf<OpenWithFeature>

        init(source: SystemShareSource) {
            _store = State(initialValue: OpenWithFeature.store(source: source))
        }

        var body: some View {
            let apps = store.apps
            Menu {
                if let preferred = apps?.preferred {
                    Button { store.send(.openButtonTapped(nil)) } label: {
                        Label { Text(L10n.OpenWith.openIn(preferred.name)) } icon: { preferred.icon }
                    }
                }
                if let all = apps?.all, !all.isEmpty {
                    Menu(L10n.OpenWith.openWith) {
                        appItems(all) { store.send(.openButtonTapped($0)) }
                    }
                }
                Divider()
                if store.canViewAsText {
                    Button { store.send(.viewAsTextButtonTapped) } label: {
                        Label { Text(L10n.OpenWith.viewAsText) } icon: { MenuIcon.viewAsText.image }
                    }
                }
                if store.printKind != nil {
                    Button { store.send(.printButtonTapped) } label: {
                        Label { Text(L10n.OpenWith.print) } icon: { MenuIcon.print.image }
                    }
                }
            } label: {
                IconGlyph(MenuIcon.openWith.image)
                    .macWorking(store.isWorking)
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabelWithTooltip(L10n.OpenWith.openWith)
            .focusedSceneValue(
                \.printPreview,
                store.printKind == nil
                    ? nil
                    : FocusedMenuAction { store.send(.printButtonTapped) }
            )
            .modifier(MacOpenWithPresentation(store: store))
        }
    }

    /// Open in the default app and Open With, for a file's right click menu in the Mac table.
    /// The feature downloads the file first; a failure goes to `onFailure` since a closed menu has
    /// nowhere to show it.
    public struct MacOpenWithMenuItems: View {
        @State private var store: StoreOf<OpenWithFeature>
        let isDefaultAppIncluded: Bool

        public init(
            item: FileItem,
            serverURL: URL,
            onFailure: @escaping @MainActor @Sendable (String) -> Void,
            isDefaultAppIncluded: Bool = true
        ) {
            _store = State(initialValue: OpenWithFeature.store(
                source: .remote(item, serverURL: serverURL),
                onFailure: onFailure
            ))
            self.isDefaultAppIncluded = isDefaultAppIncluded
        }

        public var body: some View {
            let apps = store.apps ?? MacOpenWithApps(preferred: nil, all: [])
            if isDefaultAppIncluded, let preferred = apps.preferred {
                Button { store.send(.openButtonTapped(nil)) } label: {
                    Label { Text(L10n.OpenWith.openIn(preferred.name)) } icon: { preferred.icon }
                }
                .tint(.primaryDS)
            }
            if !apps.all.isEmpty {
                MacSubmenu {
                    appItems(apps.all) { store.send(.openButtonTapped($0)) }
                } label: {
                    Label { Text(L10n.OpenWith.openWith) } icon: { MenuIcon.openWith.image }
                }
                .tint(.primaryDS)
            }
        }
    }

    public struct MacOpenWithSplitButton: View {
        @State private var store: StoreOf<OpenWithFeature>
        @Environment(\.macPreviewDownload) private var download

        public init(source: SystemShareSource) {
            _store = State(initialValue: OpenWithFeature.store(source: source))
        }

        public var body: some View {
            let apps = store.apps
            let others = apps.map { lookup in lookup.all.filter { $0.id != lookup.preferred?.id } } ?? []
            HStack(spacing: Metrics.buttonSpacing) {
                if store.canViewAsText {
                    Button(L10n.OpenWith.viewAsText) { store.send(.viewAsTextButtonTapped) }
                        .buttonStyle(.regularDS(.secondary))
                }
                if let preferred = apps?.preferred {
                    if others.isEmpty {
                        Button { store.send(.openButtonTapped(nil)) } label: { openLabel(preferred) }
                            .buttonStyle(.regularDS(.primary))
                    } else {
                        MacSplitButton(menuLabel: L10n.OpenWith.openWith) {
                            store.send(.openButtonTapped(nil))
                        } label: {
                            openLabel(preferred)
                        } items: {
                            appItems(others) { store.send(.openButtonTapped($0)) }
                        }
                    }
                } else if !others.isEmpty {
                    PopupMenu(L10n.OpenWith.openWith, valueLabel: L10n.OpenWith.openWith) {
                        appItems(others) { store.send(.openButtonTapped($0)) }
                    }
                } else if apps != nil, !store.canViewAsText, let download {
                    Button(L10n.Common.download, action: download.perform)
                        .buttonStyle(.regularDS(.primary))
                }
            }
            .disabled(store.isWorking)
            .overlay(alignment: .trailing) {
                if store.isWorking {
                    DSSpinner(size: .small).offset(x: Metrics.workingIndicatorOffset)
                }
            }
            .modifier(MacOpenWithPresentation(store: store))
        }

        private func openLabel(_ app: MacOpenWithApp) -> some View {
            Label { Text(L10n.OpenWith.openIn(app.name)) } icon: { app.icon }
        }
    }

    private struct MacOpenWithPresentation: ViewModifier {
        @Bindable var store: StoreOf<OpenWithFeature>

        func body(content: Content) -> some View {
            content
                .sheet(item: $store.rawText) { document in
                    RawTextSheet(document: document)
                }
                .featureToast(error: store.errorMessage)
        }
    }

    private struct RawTextSheet: View {
        let document: RawTextDocument
        @Environment(\.dismiss) private var dismiss

        var body: some View {
            VStack(spacing: 0) {
                HStack {
                    Text(document.name)
                        .type(.body1(.semibold), style: .primaryOnSurface)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Button(L10n.Common.done) { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
                .padding(.space16)
                Divider()
                CodeEditorView(kind: "txt", text: .constant(document.text), isEditable: false) { dismiss() }
            }
            .frame(width: Metrics.rawTextSheetWidth, height: Metrics.rawTextSheetHeight)
        }
    }

    #Preview("Menu") {
        MacOpenWithMenu(source: .local(URL(fileURLWithPath: "/System/Library/CoreServices/SystemVersion.plist")))
            .padding(.space24)
    }

    #Preview("Buttons") {
        MacOpenWithSplitButton(source: .local(URL(fileURLWithPath: "/System/Library/CoreServices/SystemVersion.plist")))
            .padding(.space24)
    }

    #Preview("No apps, Download") {
        MacOpenWithSplitButton(source: .local(URL(fileURLWithPath: "/tmp/database.sqlite")))
            .environment(\.macPreviewDownload, MacPreviewDownload {})
            .padding(.space24)
    }

    #Preview("Unavailable") {
        MacOpenWithSplitButton(source: .unavailable)
            .padding(.space24)
    }

    #Preview("Raw text") {
        RawTextSheet(document: RawTextDocument(id: UUID(), name: "README", text: "NextExplorer\nA native client."))
    }
#endif
