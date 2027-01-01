import SwiftUI

struct ScrollOrCentreGuide<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                content
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}

#Preview("Centred") {
    ScrollOrCentreGuide {
        Text("Nothing here")
    }
}
