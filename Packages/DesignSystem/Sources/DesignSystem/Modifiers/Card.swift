import SwiftUI

public extension View {
    /// Wraps content as a card: uniform padding on a `backgroundSecondary` fill rounded to
    /// `.radiusCard`, stretched full width and leading aligned. The shape sheets already use to
    /// group a form section or a summary block (`UploadReviewView`'s path/size block is the
    /// reference); use this instead of reinlining the background each time.
    func dsCard(padding: CGFloat = .space16) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.backgroundSecondary, in: RoundedRectangle(cornerRadius: .radiusCard))
    }
}

#Preview {
    VStack(spacing: .space16) {
        Text("A card").type(.body2(.regular), style: .primaryOnSurface).dsCard()
        VStack(alignment: .leading, spacing: .space8) {
            Text("Title").type(.body2(.bold), style: .primaryOnSurface)
            Text("Detail line").type(.body3(.regular), style: .secondary)
        }
        .dsCard()
    }
    .padding(.space16)
    .background(Color.backgroundPrimary)
}
