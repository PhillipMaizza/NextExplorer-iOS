#if os(macOS)
    import AppKit
#endif
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesShareLinks
import FilesSupport
import Localization
import SwiftUI

private enum Metrics {
    static let dotSize: CGFloat = .size16
    static let dotStroke: CGFloat = .borderWidthFocused
    static let lineWidth: CGFloat = .size2
    static let dotGap: CGFloat = .space12
    static let rowGap: CGFloat = .space16
    static let lineGap: CGFloat = .space4
    static let headerSpacing: CGFloat = .space16
    static let ringInset: CGFloat = -.space8
    static let ringRadius: CGFloat = .radiusMedium
    static let ringHold: Duration = .seconds(1)
    static let fullVersionsWhenCollapsed = 2
    static let fadeStart: CGFloat = 0.75
}

struct InspectorVersionsSection: View {
    static let anchor = "versions"

    let store: StoreOf<VersionsFeature>
    let history: FileVersionHistory
    let current: FileItem
    var canSaveCopy = true
    var onReveal: () -> Void = {}
    @State private var ringedID: FileItem.ID?
    @State private var disclosure = DisclosureState.collapsed
    @State private var entryHeights: [Int: CGFloat] = [:]

    private var isCollapsible: Bool {
        history.versions.count > Metrics.fullVersionsWhenCollapsed
    }

    private var isCollapsed: Bool {
        isCollapsible && !disclosure.isExpanded
    }

    private var shownVersions: ArraySlice<FileVersion> {
        isCollapsed
            ? history.versions.prefix(Metrics.fullVersionsWhenCollapsed + 1)
            : history.versions[...]
    }

    private var collapsedHeight: CGFloat? {
        let full = Metrics.fullVersionsWhenCollapsed + 1
        let heights = (0 ... full).compactMap { entryHeights[$0] }
        guard heights.count == full + 1 else { return nil }
        return heights.dropLast().reduce(0, +) + heights[full] / 2
    }

    var body: some View {
        section
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.ringRadius, style: .continuous)
                    .strokeBorder(Color.accent, lineWidth: .borderWidthFocused)
                    .padding(Metrics.ringInset)
                    .opacity(ringedID == nil ? 0 : 1)
                    .allowsHitTesting(false)
            }
            .onChange(of: store.revealRequest, initial: true) {
                guard store.revealRequest == current.id else { return }
                store.send(.revealHandled)
                disclosure = .expanded
                onReveal()
                withAnimation(DSMotion.quickFade) { ringedID = current.id }
            }
            .onChange(of: current.id) {
                disclosure = .collapsed
                entryHeights = [:]
            }
            .task(id: ringedID) {
                guard ringedID != nil else { return }
                try? await Task.sleep(for: Metrics.ringHold)
                guard !Task.isCancelled else { return }
                withAnimation(DSMotion.fadeOut) { ringedID = nil }
            }
            .padding(.bottom, .space16)
    }

    private var section: some View {
        VStack(alignment: .leading, spacing: Metrics.headerSpacing) {
            InspectorSectionHeader(
                title: L10n.FileInfo.sectionVersions,
                count: history.versions.isEmpty ? nil : history.versions.count,
                actionTitle: canDeleteAll ? L10n.FileInfo.deleteAll : nil,
                isDestructive: true,
                action: canDeleteAll ? { store.send(.deleteAllButtonTapped) } : nil
            )
            VStack(alignment: .leading, spacing: .zero) {
                entry(index: 0, isCurrent: true, isLast: history.versions.isEmpty) {
                    HStack(spacing: .space8) {
                        Text(VersionFormat.date(current.dateModified)).type(.body3(.regular))
                        DSChip(text: L10n.FileInfo.versionCurrent, tone: .amber, size: .small)
                    }
                    Text(FileSizeFormat.string(current.size)).type(.caption(.regular), style: .secondary)
                }
                ForEach(Array(shownVersions.enumerated()), id: \.element.id) { offset, version in
                    entry(index: offset + 1, isCurrent: false, isLast: version.id == history.versions.last?.id) {
                        HStack(spacing: .space8) {
                            Text(version.label ?? VersionFormat.date(version.modifiedAt))
                                .type(.body3(.regular))
                                .lineLimit(1)
                            if version.isPinned {
                                DSChip(text: L10n.FileInfo.versionKept, tone: .gray, size: .small)
                            }
                            Spacer(minLength: .zero)
                            actionsMenu(version)
                        }
                        Text(subtitle(for: version)).type(.caption(.regular), style: .secondary)
                    }
                }
            }
            .frame(height: isCollapsed ? collapsedHeight : nil, alignment: .top)
            .clipped()
            .mask {
                LinearGradient(
                    stops: [
                        .init(color: .black, location: .zero),
                        .init(color: .black, location: isCollapsed ? Metrics.fadeStart : 1),
                        .init(color: isCollapsed ? .clear : .black, location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            if isCollapsible {
                Button(disclosure.toggleTitle) {
                    withAnimation(DSMotion.quickFade) { disclosure.toggle() }
                }
                .buttonStyle(.plain)
                .type(.body3(.semibold))
                .foregroundStyle(Color.accentText)
            }
            if history.versions.isEmpty {
                Text(L10n.FileInfo.versionsNone).type(.body3(.regular), style: .secondary)
            }
            if let errorMessage = store.errorMessage {
                DSNote(errorMessage, kind: .error)
            } else if let statusMessage = store.statusMessage {
                Text(statusMessage).type(.body3(.regular), style: .secondary)
            }
        }
    }

    private var canDeleteAll: Bool {
        history.rights.canRemove && !history.versions.isEmpty
    }

    private func entry(
        index: Int,
        isCurrent: Bool,
        isLast: Bool,
        @ViewBuilder content: () -> some View
    ) -> some View {
        HStack(alignment: .top, spacing: Metrics.dotGap) {
            Circle()
                .strokeBorder(isCurrent ? Color.accent : Color.regularLine, lineWidth: Metrics.dotStroke)
                .background(Circle().fill(isCurrent ? Color.accent : Color.regularCard))
                .frame(width: Metrics.dotSize, height: Metrics.dotSize)
                .padding(.top, .space2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Metrics.lineGap) {
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.bottom, isLast ? .zero : Metrics.rowGap)
        .background(alignment: .topLeading) {
            if !isLast {
                Rectangle()
                    .fill(Color.regularLine)
                    .frame(width: Metrics.lineWidth)
                    .padding(.top, Metrics.dotSize + .space2)
                    .padding(.leading, (Metrics.dotSize - Metrics.lineWidth) / 2)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { entryHeights[index] = $0 }
        .accessibilityElement(children: .combine)
    }

    private func actionsMenu(_ version: FileVersion) -> some View {
        let isAvailable = version.isAvailable != false
        return Menu {
            if history.rights.canRestore {
                Button(L10n.FileInfo.versionRestore) { store.send(.restoreButtonTapped(version)) }
                    .disabled(!isAvailable)
            }
            if store.canViewText {
                Button(L10n.FileInfo.versionViewText) { store.send(.viewTextButtonTapped(version)) }
                    .disabled(!isAvailable)
            }
            if history.rights.canDownload {
                Button(L10n.FileInfo.versionDownload) { downloadVersion(version) }
                    .disabled(!isAvailable)
                if canSaveCopy {
                    Button(L10n.FileInfo.versionSaveCopy) { store.send(.saveCopyButtonTapped(version)) }
                        .disabled(!isAvailable)
                }
                Button(L10n.FileInfo.versionReplace) { store.send(.replaceButtonTapped(version)) }
                    .disabled(!isAvailable)
            }
            if history.rights.canRestore {
                Divider()
                Button(L10n.FileInfo.versionRename) { store.send(.renameButtonTapped(version)) }
                Button(version.pinTitle) {
                    store.send(.pinToggled(version))
                }
            }
            if history.rights.canRemove {
                Divider()
                Button(L10n.FileInfo.versionDelete, role: .destructive) { store.send(.deleteButtonTapped(version)) }
            }
        } label: {
            IconKit.moreOptions.foregroundStyle(Color.secondaryDS)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel(L10n.FileInfo.versionActions)
    }

    private func downloadVersion(_ version: FileVersion) {
        #if os(macOS)
            guard let name = store.state.downloadName(of: version, target: nil) else { return }
            let panel = NSSavePanel()
            panel.nameFieldStringValue = name
            guard panel.runModal() == .OK, let destination = panel.url else { return }
            store.send(.downloadDestinationChosen(version, of: nil, destination))
        #else
            store.send(.downloadButtonTapped(version))
        #endif
    }

    private func subtitle(for version: FileVersion) -> String {
        var parts: [String] = []
        if version.label != nil {
            parts.append(VersionFormat.date(version.modifiedAt))
        }
        if let author = version.author?.label {
            parts.append(author)
        }
        parts.append(FileSizeFormat.string(version.size))
        return parts.joined(separator: InspectorMetrics.separator)
    }
}

#Preview("Versions") {
    let hour: TimeInterval = 3_600
    let history = FileVersionHistory(
        isEnabled: true,
        versions: [
            FileVersion(
                id: "v2",
                size: 18_400,
                modifiedAt: Date().addingTimeInterval(-hour * 3),
                capturedAt: Date().addingTimeInterval(-hour * 2)
            ),
            FileVersion(
                id: "v1",
                size: 16_100,
                modifiedAt: Date().addingTimeInterval(-hour * 50),
                capturedAt: Date().addingTimeInterval(-hour * 49),
                label: "Before edits",
                isPinned: true
            ),
        ],
        totalBytes: 34_500,
        rights: .init(canSee: true, canDownload: true, canRestore: true, canRemove: true)
    )
    return InspectorVersionsSection(
        store: Store(initialState: VersionsFeature.State()) { VersionsFeature() },
        history: history,
        current: FileItem(
            name: SampleName.notesMarkdown,
            path: "Docs",
            dateModified: Date(),
            size: 19_000,
            kind: "md"
        )
    )
    .padding(InspectorMetrics.padding)
    .frame(width: InspectorMetrics.width)
    .background(Color.regularCard)
}

#Preview("Versions, collapsed") {
    let hour: TimeInterval = 3_600
    let history = FileVersionHistory(
        isEnabled: true,
        versions: (1 ... 6).map { step in
            FileVersion(
                id: "v\(step)",
                size: 18_400,
                modifiedAt: Date().addingTimeInterval(-hour * Double(step)),
                capturedAt: Date().addingTimeInterval(-hour * Double(step))
            )
        },
        totalBytes: 110_400,
        rights: .init(canSee: true, canDownload: true, canRestore: true, canRemove: true)
    )
    return InspectorVersionsSection(
        store: Store(initialState: VersionsFeature.State()) { VersionsFeature() },
        history: history,
        current: FileItem(
            name: SampleName.notesMarkdown,
            path: "Docs",
            dateModified: Date(),
            size: 19_000,
            kind: "md"
        )
    )
    .padding(InspectorMetrics.padding)
    .frame(width: InspectorMetrics.width)
    .background(Color.regularCard)
}
