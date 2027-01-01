import SwiftUI

private enum Constants {
    static let maxInitials = 2
    static let layoutDiameter: CGFloat = 120
    /// Lets two letters shrink to fit the smallest avatars (the 20 pt sharer avatar on a Shared row).
    static let minimumTextScale: CGFloat = 0.4
    static let textInsetFraction: CGFloat = 0.2
}

/// Circular avatar. The server has no profile picture field today (confirmed against
/// `backend/src/services/users/utils.js`'s `toClientUser`), so `imageURL` is always nil in
/// practice and this always falls back to initials. `imageURL` still exists so this
/// doesn't need to change the day one ships.
public struct AvatarView: View {
    let displayName: String
    let imageURL: URL?
    let size: CGFloat
    /// Picks a per person tint, with initials sized to the circle; nil keeps the accent look.
    let tintKey: String?

    init(displayName: String, imageURL: URL? = nil, size: CGFloat, tintKey: String? = nil) {
        self.displayName = displayName
        self.imageURL = imageURL
        self.size = size
        self.tintKey = tintKey
    }

    public static func person(_ name: String, size: CGFloat) -> AvatarView {
        AvatarView(displayName: name, size: size, tintKey: name)
    }

    private var initials: String {
        let letters = displayName
            .split(separator: " ")
            .prefix(Constants.maxInitials)
            .compactMap(\.first)
        return letters.isEmpty ? "?" : String(letters).uppercased()
    }

    public var body: some View {
        Group {
            if let imageURL {
                AsyncImage(url: imageURL) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        initialsView
                    }
                }
            } else {
                initialsView
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .glowsWhenRedacted()
    }

    private var initialsView: some View {
        Circle()
            .fill(tintKey.map(Color.categoricalFill) ?? Color.accent)
            .overlay {
                if let tintKey {
                    AvatarLabel(text: initials, size: size, color: Color.categoricalText(for: tintKey))
                } else {
                    AvatarLabel(text: initials, size: size, color: .onAccent)
                }
            }
    }
}

public struct AvatarLabel: View {
    let text: String
    let size: CGFloat
    let color: Color

    public init(text: String, size: CGFloat, color: Color) {
        self.text = text
        self.size = size
        self.color = color
    }

    public var body: some View {
        Text(text)
            .type(.headline1)
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(Constants.minimumTextScale)
            .padding(.horizontal, Constants.layoutDiameter * Constants.textInsetFraction)
            .frame(width: Constants.layoutDiameter, height: Constants.layoutDiameter)
            .scaleEffect(size / Constants.layoutDiameter)
            .frame(width: size, height: size)
    }
}

#Preview {
    AvatarView(
        displayName: "Jane Doe",
        imageURL: nil,
        size: .size40
    )
    .colorScheme(.dark)
    AvatarView(
        displayName: "Jane Doe",
        imageURL: nil,
        size: .size40
    )
    .colorScheme(.light)
    AvatarView.person("Lea Sato", size: .size24)
    AvatarView.person("Lea Sato", size: .size72)
    AvatarView.person("Lea Sato", size: .size96)
}
