import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

/// Shared layout constants for the admin user detail screen and its sheets. Split files under
/// `UserManagement/` alias this as `Metrics` so their bodies read unchanged.
enum UserDetailMetrics {
    static let avatarSize: CGFloat = .size56
    static let contentSpacing: CGFloat = .space24
    static let cardSpacing: CGFloat = .space12
    static let cardTitleSpacing: CGFloat = .space8
    static let cardPadding: CGFloat = .space16
    static let cardCornerRadius: CGFloat = .radiusCard
    static let dangerFillOpacity: Double = .opacityTint
    static let dangerBorderOpacity = 0.3
    static let horizontalPadding: CGFloat = .space16
    static let rowIconSize: CGFloat = .size16
    static let volumeSheetSpacing: CGFloat = .space24
}

private typealias Metrics = UserDetailMetrics

/// A section: an optional uppercase header over a rounded `backgroundSecondary` box. The
/// header sits outside the box so the tabs read as a list of labelled sections rather than
/// nested titled cards. Pass no title for a plain card (an intro blurb, a single note).
struct Card<Accessory: View, Content: View>: View {
    let title: String?
    let footer: String?
    let accessory: Accessory
    @ViewBuilder let content: Content

    init(
        _ title: String? = nil,
        footer: String? = nil,
        @ViewBuilder accessory: () -> Accessory = { EmptyView() },
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.footer = footer
        self.accessory = accessory()
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Metrics.cardTitleSpacing) {
            if let title {
                HStack {
                    DSFieldLabel(title).cardTitleEdge()
                    accessory
                }
            }
            VStack(alignment: .leading, spacing: Metrics.cardSpacing) {
                content
            }
            .shimmersWhenRedacted()
            .padding(Metrics.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: Metrics.cardCornerRadius).fill(Color.backgroundSecondary))
            if let footer {
                Text(footer)
                    .type(.body3(.regular), style: .secondary)
                    .padding(.horizontal, .space4)
            }
        }
    }
}

#Preview {
    Card(L10n.UserDetail.volumeSheetTitleNew) {
        ForEach([ShareAccessMode.readwrite, .readonly], id: \.self) { mode in
            DSChip(text: mode.title, tone: mode.chipTone, size: .small)
        }
    }
    .padding()
}
