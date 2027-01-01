import DesignSystem
import Localization
import SwiftUI

public enum FileRowMark: Equatable, Sendable {
    case person(String)
    case shareLink
}

struct FileRowMarkView: View {
    let mark: FileRowMark

    var body: some View {
        switch mark {
        case let .person(name):
            AvatarView.person(name, size: .size24)
                .accessibilityLabel(L10n.Trash.deletedBy(name))
        case .shareLink:
            IconKit.link
                .iconFrame(.iconXSmall)
                .foregroundStyle(Color.secondaryDS)
                .frame(width: .size24, height: .size24)
                .background(Circle().fill(Color.backgroundPrimary))
                .accessibilityLabel(L10n.Trash.deletedThroughShareLink)
        }
    }
}

#Preview {
    HStack {
        FileRowMarkView(mark: .person("Jamie Rivera"))
        FileRowMarkView(mark: .shareLink)
    }
}
