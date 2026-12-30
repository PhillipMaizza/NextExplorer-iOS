import CoreModels
import SwiftUI

private enum Metrics {
    static let crumbGlyph: CGFloat = .space8
    #if os(macOS)
        static var titleType: Typography.TextType {
            .display
        }
    #else
        static var titleType: Typography.TextType {
            .headline2
        }
    #endif
}

public enum PaneInset {
    public static let card: CGFloat = .space16
    public static let header: CGFloat = .size40
    public static let section: CGFloat = .space32
    public static let sectionHeader: CGFloat = .space8
    public static let listGap: CGFloat = .space16
}

public extension EnvironmentValues {
    @Entry var paneSubtitleRedaction: RedactionReasons = []
}

public struct PaneHeader<Tools: View>: View {
    @Environment(\.paneSubtitleRedaction) private var subtitleRedaction
    private let title: String
    private let subtitle: String?
    private let crumbs: [PathCrumb]
    private let onCrumbTapped: (PathCrumb) -> Void
    private let inset: CGFloat
    private let bottom: CGFloat
    private let tools: () -> Tools

    public init(
        title: String,
        subtitle: String? = nil,
        crumbs: [PathCrumb] = [],
        onCrumbTapped: @escaping (PathCrumb) -> Void = { _ in },
        inset: CGFloat = PaneInset.header,
        bottom: CGFloat = .zero,
        @ViewBuilder tools: @escaping () -> Tools
    ) {
        self.title = title
        self.subtitle = subtitle
        self.crumbs = crumbs
        self.onCrumbTapped = onCrumbTapped
        self.inset = inset
        self.bottom = bottom
        self.tools = tools
    }

    public var body: some View {
        HStack(spacing: .space16) {
            VStack(alignment: .leading, spacing: .space8) {
                if !crumbs.isEmpty {
                    PaneCrumbs(crumbs: crumbs, onTap: onCrumbTapped)
                }
                Text(title)
                    .type(Metrics.titleType)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .accessibilityAddTraits(.isHeader)
                if let subtitle {
                    Text(subtitle)
                        .type(.body2(.regular), style: .secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .redacted(reason: subtitleRedaction)
                        .accessibilityHidden(!subtitleRedaction.isEmpty)
                }
            }
            Spacer(minLength: .zero)
            tools()
                .fixedSize(horizontal: true, vertical: false)
                .layoutPriority(1)
        }
        .padding(.horizontal, inset)
        .padding(.top, .space32)
        .padding(.bottom, bottom)
    }
}

public extension PaneHeader where Tools == EmptyView {
    init(
        title: String,
        subtitle: String? = nil,
        crumbs: [PathCrumb] = [],
        onCrumbTapped: @escaping (PathCrumb) -> Void = { _ in },
        inset: CGFloat = PaneInset.header,
        bottom: CGFloat = .zero
    ) {
        self.init(
            title: title,
            subtitle: subtitle,
            crumbs: crumbs,
            onCrumbTapped: onCrumbTapped,
            inset: inset,
            bottom: bottom
        ) { EmptyView() }
    }
}

public struct PaneCrumbs: View {
    private let crumbs: [PathCrumb]
    private let onTap: (PathCrumb) -> Void

    public init(crumbs: [PathCrumb], onTap: @escaping (PathCrumb) -> Void) {
        self.crumbs = crumbs
        self.onTap = onTap
    }

    public var body: some View {
        HStack(spacing: .space4) {
            ForEach(Array(crumbs.enumerated()), id: \.offset) { index, crumb in
                if index > 0 {
                    IconKit.chevronRight
                        .resizable()
                        .scaledToFit()
                        .regularSquare(Metrics.crumbGlyph)
                        .accessibilityHidden(true)
                }
                if index == crumbs.count - 1 {
                    Text(crumb.title)
                        .lineLimit(1)
                        .truncationMode(.middle)
                } else {
                    Button(crumb.title) { onTap(crumb) }
                        .buttonStyle(.plain)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    #if os(macOS)
                        .pointerStyle(.link)
                    #endif
                }
            }
        }
        .type(.body3(.semibold), style: .secondary)
    }
}

public struct PaneCard<Content: View, Tools: View>: View {
    private let title: String?
    private let subtitle: String?
    private let crumbs: [PathCrumb]
    private let onCrumbTapped: (PathCrumb) -> Void
    private let reserve: CGFloat
    private let content: () -> Content
    private let tools: () -> Tools

    public init(
        title: String?,
        subtitle: String?,
        crumbs: [PathCrumb] = [],
        onCrumbTapped: @escaping (PathCrumb) -> Void = { _ in },
        reserve: CGFloat = .zero,
        @ViewBuilder content: @escaping () -> Content,
        @ViewBuilder tools: @escaping () -> Tools
    ) {
        self.title = title
        self.subtitle = subtitle
        self.crumbs = crumbs
        self.onCrumbTapped = onCrumbTapped
        self.reserve = reserve
        self.content = content
        self.tools = tools
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: .zero) {
            if let title {
                PaneHeader(title: title, subtitle: subtitle, crumbs: crumbs, onCrumbTapped: onCrumbTapped, tools: tools)
            }
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .clipShape(SplitCardShape(reserve: reserve))
        .background(
            SplitCardShape(reserve: reserve)
                .fill(Color.regularCard)
                .elevation(.card)
        )
        .padding([.trailing, .bottom], PaneInset.card)
    }
}

public extension PaneCard where Tools == EmptyView {
    init(
        title: String?,
        subtitle: String?,
        reserve: CGFloat = .zero,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(title: title, subtitle: subtitle, reserve: reserve, content: content) { EmptyView() }
    }
}

private struct SplitCardShape: Shape {
    var reserve: CGFloat

    var animatableData: CGFloat {
        get { reserve }
        set { reserve = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let radius = CGFloat.radiusCard
        var path = Path()
        guard reserve > .zero else {
            path.addRoundedRect(in: rect, cornerSize: CGSize(width: radius, height: radius), style: .continuous)
            return path
        }
        let mainWidth = max(.zero, rect.width - reserve)
        let side = rect.width - mainWidth - InspectorMetrics.gap
        path.addRoundedRect(
            in: CGRect(x: rect.minX, y: rect.minY, width: mainWidth, height: rect.height),
            cornerSize: CGSize(width: radius, height: radius),
            style: .continuous
        )
        if side > .zero {
            path.addRoundedRect(
                in: CGRect(x: rect.maxX - side, y: rect.minY, width: side, height: rect.height),
                cornerSize: CGSize(width: radius, height: radius),
                style: .continuous
            )
        }
        return path
    }
}

#if os(macOS)
    #Preview("Pane card") {
        PaneCard(title: "Thumbnails", subtitle: "Control how previews are generated.") {
            FormPage {
                FormGroup("General") {
                    FormRow(SampleName.showHiddenFiles) {
                        Toggle(SampleName.showHiddenFiles, isOn: .constant(true)).labelsHidden()
                    }
                }
            }
        } tools: {
            Button(SampleName.saveChanges) {}.buttonStyle(.ds(.primary))
        }
        .background(Color.regularChrome)
        .previewCanvas(.settingsPane)
    }

    #Preview("Pane card, no subtitle, split") {
        PaneCard(title: "General", subtitle: nil, reserve: InspectorMetrics.reserve) {
            FormPage {
                FormGroup("General") {
                    FormRow(SampleName.showHiddenFiles) {
                        Toggle(SampleName.showHiddenFiles, isOn: .constant(true)).labelsHidden()
                    }
                }
            }
        }
        .background(Color.regularChrome)
        .previewCanvas(.settingsPane)
    }

    #Preview("Header with tools") {
        PaneHeader(title: "Shared") {
            DSSegmentedControl("Shared", options: ["By me", "With me"], selection: .constant("By me")) { $0 }
        }
        .frame(width: 700)
        .background(Color.regularCard)
    }
#endif

#Preview("Header with crumbs, largest text") {
    PaneHeader(
        title: SampleName.documents,
        subtitle: "1 folder, 13 files",
        crumbs: [
            PathCrumb(title: "Browse", path: ""),
            PathCrumb(title: SampleName.documents, path: SampleName.documents),
        ],
        inset: PaneInset.sectionHeader,
        bottom: PaneInset.listGap
    )
    .frame(width: 700)
    .background(Color.regularCard)
    .regularTextScale(TextScale.range.upperBound)
}
