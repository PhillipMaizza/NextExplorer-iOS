import SwiftUI

struct PageDim: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Color.black
            .opacity(colorScheme == .dark ? .opacityDim : .opacitySelection)
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

#Preview {
    PageDim()
}
