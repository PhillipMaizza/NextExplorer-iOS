#if os(iOS)
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    private enum Metrics {
        static let headerFade: CGFloat = .space16
    }

    public struct PadPushedPage<Tools: View, Content: View>: View {
        private let title: String
        private let subtitle: String?
        private let canGoBack: () -> Bool
        private let onBack: () -> Void
        private let onBlocked: () -> Void
        private let tools: () -> Tools
        private let content: () -> Content

        public init(
            title: String,
            subtitle: String? = nil,
            canGoBack: @escaping () -> Bool = { true },
            onBack: @escaping () -> Void,
            onBlocked: @escaping () -> Void = {},
            @ViewBuilder tools: @escaping () -> Tools,
            @ViewBuilder content: @escaping () -> Content
        ) {
            self.title = title
            self.subtitle = subtitle
            self.canGoBack = canGoBack
            self.onBack = onBack
            self.onBlocked = onBlocked
            self.tools = tools
            self.content = content
        }

        public var body: some View {
            VStack(alignment: .leading, spacing: .zero) {
                PaneHeader(title: title, subtitle: subtitle, bottom: .zero)
                content()
                    .overlay(alignment: .top) {
                        LinearGradient(
                            colors: [.regularCard, .regularCard.opacity(0)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(height: Metrics.headerFade)
                        .allowsHitTesting(false)
                    }
            }
            .background(Color.regularCard)
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden()
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: onBack) {
                        Label { Text(L10n.Common.back) } icon: { IconKit.back }
                    }
                    .tint(Color.regularChromeText)
                }
                PadToolsItem(tools: tools)
            }
            .transferRingToolbar()
            .background(SwipeBackEnabler(canGoBack: canGoBack, onBlocked: onBlocked))
        }
    }

    private struct PadToolsItem<Tools: View>: ToolbarContent {
        let tools: () -> Tools

        var body: some ToolbarContent {
            if #available(iOS 26.0, *) {
                item.sharedBackgroundVisibility(.hidden)
            } else {
                item
            }
        }

        private var item: some ToolbarContent {
            ToolbarItem(placement: .topBarTrailing) {
                tools()
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
    }

    public extension PadPushedPage where Tools == EmptyView {
        init(
            title: String,
            subtitle: String? = nil,
            onBack: @escaping () -> Void,
            @ViewBuilder content: @escaping () -> Content
        ) {
            self.init(title: title, subtitle: subtitle, onBack: onBack, tools: { EmptyView() }, content: content)
        }
    }

    #Preview("Pushed page") {
        NavigationStack {
            PadPushedPage(title: "Morgan Diaz", subtitle: "morgan@example.com", onBack: {}) {
                Button(SampleName.saveChanges) {}.buttonStyle(.ds(.primary))
            } content: {
                FormPage {
                    FormGroup("General Info") {
                        FormRow("Display Name") { Text("Morgan Diaz") }
                    }
                }
            }
        }
        .regularPalette()
        .frame(width: 900, height: 700)
    }
#endif
