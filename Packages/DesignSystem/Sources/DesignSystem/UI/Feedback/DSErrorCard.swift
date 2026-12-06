import SwiftUI

/// A full width inline error card: a leading warning icon and an error styled message on a
/// red tinted rounded background. Used wherever a screen surfaces a failed action without an
/// alert (form submits, panel loads).
public struct DSErrorCard: View {
    private let message: String

    public init(_ message: String) {
        self.message = message
    }

    public var body: some View {
        DSNote(message, kind: .error)
    }
}

struct DSNoticeCard: View {
    let icon: Image
    let tint: Color
    let style: Typography.TextStyle
    let message: String

    var body: some View {
        HStack(alignment: .center, spacing: .space8) {
            icon
                .resizable().scaledToFit()
                .frame(width: .iconSmall, height: .iconSmall)
                .foregroundStyle(tint)
            Text(message)
                .type(.body3(.semibold), style: style)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.space16)
        .background(RoundedRectangle(cornerRadius: .radiusCard)
            .fill(tint.opacity(.opacityFaint)))
    }
}

#Preview {
    DSErrorCard("Couldn't reach the server. Check your connection and try again.")
        .padding()
}
