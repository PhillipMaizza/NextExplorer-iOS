import SwiftUI

public struct ScrollOrCentreGuide<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.refresh) private var refresh

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        GeometryReader { proxy in
            ScrollView {
                content
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(refresh == nil ? .basedOnSize : .always)
        }
    }
}

#Preview("Centred") {
    ScrollOrCentreGuide {
        Text("Nothing here")
    }
}
