import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

/// View local settings search: hides individual preference rows, and whole sections once none
/// of their rows match. Empty query shows everything and rereveals the contextual sections.
struct SettingsSearchFilter {
    let query: String

    var isActive: Bool {
        !query.isEmpty
    }

    func matches(_ label: String) -> Bool {
        query.isEmpty || label.localizedCaseInsensitiveContains(query)
    }

    /// True when the query is empty or at least one of `labels` matches: used to drop a whole
    /// section (and its header) once none of its rows match.
    func anyMatch(_ labels: [String]) -> Bool {
        labels.contains(where: matches)
    }
}

// MARK: General

struct GeneralSettingsSection: View {
    @Bindable var store: StoreOf<SettingsFeature>
    let filter: SettingsSearchFilter

    @AppStorage(AppStorageKeys.dateDisplayFormat) private var dateFormatRaw = DateDisplayFormat.system.rawValue
    @AppStorage(AppStorageKeys.renderHTMLPages) private var shouldRenderHTMLPages = false
    @AppStorage(AppStorageKeys.renderMarkdownPages) private var shouldRenderMarkdownPages = false
    @AppStorage(AppStorageKeys.openOfficeInEditor) private var shouldOpenOfficeInEditor = true
    @AppStorage(AppStorageKeys.hapticsEnabled) private var isHapticsEnabled = true
    @AppStorage(AppStorageKeys.appLanguage) private var appLanguage = ""

    private var currentLanguageLabel: String {
        appLanguage.isEmpty ? L10n.Language.systemDefault : LocalizationOverride.displayName(for: appLanguage)
    }

    private var dateFormat: Binding<DateDisplayFormat> {
        Binding(
            get: { DateDisplayFormat(rawValue: dateFormatRaw) ?? .system },
            set: { dateFormatRaw = $0.rawValue }
        )
    }

    var body: some View {
        if filter.anyMatch([
            L10n.Settings.toggleShowHiddenFiles,
            L10n.Settings.toggleRenderHTML,
            L10n.Settings.toggleRenderMarkdown,
            L10n.Settings.rowDateFormat,
            L10n.Settings.rowLanguage,
            L10n.Settings.toggleHaptics,
        ]) {
            Section {
                if filter.matches(L10n.Settings.toggleShowHiddenFiles) {
                    DSToggleRow(
                        title: L10n.Settings.toggleShowHiddenFiles,
                        icon: IconKit.eye,
                        isOn: $store.preferences.shouldShowHiddenFiles.sending(\.preferences.showHiddenFilesToggled)
                    )
                }
                if filter.matches(L10n.Settings.toggleRenderHTML) {
                    DSToggleRow(title: L10n.Settings.toggleRenderHTML, icon: IconKit.web, isOn: $shouldRenderHTMLPages)
                }
                if filter.matches(L10n.Settings.toggleRenderMarkdown) {
                    DSToggleRow(
                        title: L10n.Settings.toggleRenderMarkdown,
                        icon: IconKit.textformat,
                        isOn: $shouldRenderMarkdownPages
                    )
                }
                if !Platform.isMac, filter.matches(L10n.Settings.rowDateFormat) {
                    NavigationLink {
                        DateFormatPickerView(selection: dateFormat)
                    } label: {
                        SettingsValueLabel(
                            title: L10n.Settings.rowDateFormat,
                            value: dateFormat.wrappedValue.title,
                            icon: IconKit.calendar
                        )
                    }
                }
                if filter.matches(L10n.Settings.rowLanguage) {
                    NavigationLink {
                        LanguagePickerView()
                    } label: {
                        SettingsValueLabel(
                            title: L10n.Settings.rowLanguage,
                            value: currentLanguageLabel,
                            icon: IconKit.language
                        )
                        .fullRowHitArea()
                    }
                }
                #if os(iOS)
                    if filter.matches(L10n.Settings.toggleHaptics) {
                        DSToggleRow(title: L10n.Settings.toggleHaptics, icon: IconKit.haptics, isOn: $isHapticsEnabled)
                    }
                #endif
            } header: {
                SettingsSectionHeader(L10n.Settings.sectionGeneral)
            }
            .listRowBackground(Color.backgroundSecondary)
        }
        if store.serverInfo.isOfficeEditorAvailable, filter.matches(L10n.Settings.toggleOpenInOnlyOffice) {
            Section {
                DSToggleRow(
                    title: L10n.Settings.toggleOpenInOnlyOffice,
                    icon: IconKit.rename,
                    isOn: $shouldOpenOfficeInEditor
                )
            } header: {
                SettingsSectionHeader(L10n.Settings.sectionOnlyOffice)
            } footer: {
                if !filter.isActive {
                    Text(L10n.Settings.toggleOpenInOnlyOfficeFooter)
                        .type(.body3(.regular), style: .tertiary)
                }
            }
            .listRowBackground(Color.backgroundSecondary)
        }
    }
}

// MARK: Display

struct DisplaySettingsSection: View {
    @Bindable var store: StoreOf<SettingsFeature>
    let filter: SettingsSearchFilter

    @AppStorage(AppStorageKeys.appearanceMode) private var appearance = AppearanceMode.system
    @AppStorage(AppStorageKeys.thumbnailSize) private var thumbnailSizeRaw = ThumbnailSize.medium.rawValue
    @AppStorage(AppStorageKeys.showFilenameExtensions) private var shouldShowFilenameExtensions = true
    @AppStorage(AppStorageKeys.showExtensionWhenRenaming) private var shouldShowExtensionWhenRenaming = false
    @AppStorage(AppStorageKeys.showTabLabels) private var shouldShowTabLabels = false
    @Environment(\.isSplitViewDetail) private var isSplitViewDetail

    private var thumbnailSize: Binding<ThumbnailSize> {
        Binding(
            get: { ThumbnailSize(rawValue: thumbnailSizeRaw) ?? .medium },
            set: { thumbnailSizeRaw = $0.rawValue }
        )
    }

    var body: some View {
        if filter.anyMatch([
            L10n.Settings.rowAppearance,
            L10n.Settings.toggleShowThumbnails,
            L10n.Settings.rowThumbnailSize,
            L10n.Settings.toggleShowExtensions,
            L10n.Settings.toggleShowExtensionWhenRenaming,
            L10n.Settings.toggleShowTabLabels,
        ]) {
            Section {
                if filter.matches(L10n.Settings.rowAppearance) {
                    DSMenuPickerRow(selection: $appearance, value: appearance.title) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    } label: {
                        Label {
                            Text(L10n.Settings.rowAppearance).type(.body2(.regular), style: .primaryOnSurface)
                        } icon: {
                            IconKit.darkMode
                                .resizable()
                                .scaledToFit()
                                .foregroundStyle(Color.secondaryDS)
                                .frame(width: .size20, height: .size20)
                        }
                    }
                    .tint(Color.secondaryDS)
                    .hapticFeedback(.selection, trigger: appearance)
                }
                if !Platform.isMac, filter.matches(L10n.Settings.toggleShowThumbnails) {
                    DSToggleRow(
                        title: L10n.Settings.toggleShowThumbnails,
                        icon: IconKit.photo,
                        isOn: $store.preferences.shouldShowThumbnails.sending(\.preferences.setShowThumbnails)
                    )
                }
                if !Platform.isMac, filter.matches(L10n.Settings.rowThumbnailSize) {
                    DSMenuPickerRow(selection: thumbnailSize, value: thumbnailSize.wrappedValue.title) {
                        ForEach(ThumbnailSize.allCases) { size in
                            Text(size.title).tag(size)
                        }
                    } label: {
                        Label {
                            Text(L10n.Settings.rowThumbnailSize).type(.body2(.regular), style: .primaryOnSurface)
                        } icon: {
                            IconKit.squareGrid
                                .resizable()
                                .scaledToFit()
                                .foregroundStyle(Color.secondaryDS)
                                .frame(width: .size20, height: .size20)
                        }
                    }
                    .tint(Color.secondaryDS)
                    .hapticFeedback(.selection, trigger: thumbnailSizeRaw)
                }
                if filter.matches(L10n.Settings.toggleShowExtensions) {
                    DSToggleRow(
                        title: L10n.Settings.toggleShowExtensions,
                        icon: IconKit.tag,
                        isOn: $shouldShowFilenameExtensions
                    )
                }
                if filter.matches(L10n.Settings.toggleShowExtensionWhenRenaming) {
                    DSToggleRow(
                        title: L10n.Settings.toggleShowExtensionWhenRenaming,
                        icon: IconKit.rename,
                        onInfo: { store.send(.renameExtensionInfoButtonTapped) },
                        isOn: $shouldShowExtensionWhenRenaming
                    )
                }
                // Tab labels only exist on the bottom tab bar (compact). iPad uses the sidebar,
                // so the toggle is meaningless there.
                if !Platform.isMac, !isSplitViewDetail, filter.matches(L10n.Settings.toggleShowTabLabels) {
                    DSToggleRow(
                        title: L10n.Settings.toggleShowTabLabels,
                        icon: IconKit.folder,
                        isOn: $shouldShowTabLabels
                    )
                }
            } header: {
                SettingsSectionHeader(L10n.Settings.sectionDisplay)
            }
            .listRowBackground(Color.backgroundSecondary)
            .dsSheet(isPresented: .shown(
                store.prompt == .renameExtensionInfo,
                onDismiss: { store.send(.promptDismissed(.renameExtensionInfo)) }
            )) {
                DSInfoSheet(
                    title: L10n.Settings.toggleShowExtensionWhenRenaming,
                    message: L10n.Settings.toggleShowExtensionWhenRenamingInfo
                ) {
                    store.send(.promptDismissed(.renameExtensionInfo))
                }
            }
        }
    }
}

// MARK: Storage

struct StorageSettingsSection: View {
    let store: StoreOf<SettingsFeature>
    let filter: SettingsSearchFilter

    @AppStorage(AppStorageKeys.keepClipboardAfterCopy) private var shouldKeepClipboardAfterCopy = false

    var body: some View {
        if filter.anyMatch([
            L10n.Settings.toggleKeepClipboard,
            L10n.Settings.rowRemoveAllDownloads,
            L10n.Settings.rowClearCache,
        ]) {
            Section {
                if !Platform.isMac, filter.matches(L10n.Settings.toggleKeepClipboard) {
                    DSToggleRow(
                        title: L10n.Settings.toggleKeepClipboard,
                        subtitle: L10n.Settings.toggleKeepClipboardSubtitle,
                        icon: IconKit.paste,
                        isOn: $shouldKeepClipboardAfterCopy
                    )
                }
                if !Platform.isMac, filter.matches(L10n.Settings.rowRemoveAllDownloads) {
                    DSNavigationRow(
                        title: L10n.Settings.rowRemoveAllDownloads,
                        icon: IconKit.delete,
                        accessory: .detail(FileSizeFormat.string(store.storage.downloadsSize)),
                        role: .accent
                    ) {
                        store.send(.storage(.removeAllDownloadsButtonTapped))
                    }
                    .disabled(store.storage.removeAllDownloadsPhase.isRunning || !store.storage.hasDownloads)
                    .settingsDimmed(!store.storage.hasDownloads)
                }
                if filter.matches(L10n.Settings.rowClearCache) {
                    DSNavigationRow(
                        title: L10n.Settings.rowClearCache,
                        icon: IconKit.delete,
                        accessory: .detail(FileSizeFormat.string(store.storage.cacheSize)),
                        role: .accent
                    ) {
                        store.send(.storage(.clearCacheButtonTapped))
                    }
                    .disabled(store.storage.clearCachePhase.isRunning || store.storage.cacheSize == 0)
                    .settingsDimmed(store.storage.cacheSize <= 0)
                }
            } header: {
                SettingsSectionHeader(L10n.Settings.sectionStorage)
            } footer: {
                if !filter.isActive {
                    Text(Platform.isMac ? L10n.Settings.storageFootnoteMac : L10n.Settings.storageFootnote)
                        .type(.body3(.regular), style: .tertiary)
                }
            }
            .listRowBackground(Color.backgroundSecondary)
        }
    }
}

// MARK: Legal

struct LegalSettingsSection: View {
    let filter: SettingsSearchFilter

    @Environment(\.openURL) private var openURL

    var body: some View {
        if filter.anyMatch([L10n.Settings.rowPrivacyPolicy, L10n.Settings.rowTermsOfUse]) {
            Section {
                if filter.matches(L10n.Settings.rowPrivacyPolicy) {
                    legalRow(title: L10n.Settings.rowPrivacyPolicy, icon: IconKit.handRaised, link: AppLinks.privacy)
                }
                if filter.matches(L10n.Settings.rowTermsOfUse) {
                    legalRow(title: L10n.Settings.rowTermsOfUse, icon: IconKit.document, link: AppLinks.terms)
                }
            } header: {
                SettingsSectionHeader(L10n.Settings.sectionLegal)
            }
            .listRowBackground(Color.backgroundSecondary)
        }
    }

    private func legalRow(title: String, icon: Image, link: URL) -> some View {
        Button {
            openURL(link)
        } label: {
            Label {
                HStack {
                    Text(title).type(.body2(.regular), style: .primaryOnSurface)
                    Spacer()
                    IconKit.externalLink
                        .resizable()
                        .scaledToFit()
                        .foregroundStyle(Color.secondaryDS)
                        .frame(width: .iconXSmall, height: .iconXSmall)
                }
            } icon: {
                icon
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(Color.secondaryDS)
                    .frame(width: .size20, height: .size20)
            }
            .fullRowHitArea()
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
    }
}

@MainActor
private func previewSections(
    filter: SettingsSearchFilter = SettingsSearchFilter(query: ""),
    @ViewBuilder _ section: (StoreOf<SettingsFeature>, SettingsSearchFilter) -> some View
) -> some View {
    let store = StoreOf<SettingsFeature>(initialState: .preview) { EmptyReducer() }
    return DSGroupedList { section(store, filter) }
}

#Preview("General") {
    previewSections { GeneralSettingsSection(store: $0, filter: $1) }
}

#Preview("Display") {
    previewSections { DisplaySettingsSection(store: $0, filter: $1) }
}

#Preview("Storage") {
    previewSections { StorageSettingsSection(store: $0, filter: $1) }
}

#Preview("Legal") {
    previewSections { LegalSettingsSection(filter: $1) }
}

#Preview("Search without a match") {
    previewSections(filter: SettingsSearchFilter(query: "zzz")) { GeneralSettingsSection(store: $0, filter: $1) }
}
